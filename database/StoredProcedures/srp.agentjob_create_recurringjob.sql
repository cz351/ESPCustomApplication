USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

/***********************************************************************
Procedure:
    srp.agentjob_create_recurringjob

Purpose:
    - Create a recurring agent job instance based on job template
    - Calculate next run time using occurs_in_every_minutes
    - Insert a new activated agent job record

Parameters:
    @id            BIGINT
    @returnresult  NVARCHAR(200) OUTPUT
***********************************************************************/
CREATE PROCEDURE [srp].[agentjob_create_recurringjob]
(
	@run_from NVARCHAR(100) = '',
    @id BIGINT,
    @returnresult NVARCHAR(200) = NULL OUTPUT
)
AS
BEGIN
    SET NOCOUNT ON;
     ------------------------------------------------------------
    -- Context & logging
    ------------------------------------------------------------
    DECLARE
        @session_id INT = @@SPID,
        @proc          SYSNAME = OBJECT_SCHEMA_NAME(@@PROCID) + '.' + OBJECT_NAME(@@PROCID),
        @corr_id       UNIQUEIDENTIFIER =  COALESCE(CAST(SESSION_CONTEXT(N'correlationid') AS UNIQUEIDENTIFIER),NEWID()),
        @level_error INT = 1,
        @level_info  INT = 3,
        @level_trace INT = 5;

    DECLARE @id_agentjob TABLE
        (
            id BIGINT
        );

    EXEC sys.sp_set_session_context @key = N'correlationid', @value = @corr_id;
    --------------------------------------------------------------------
    -- Messages
    --------------------------------------------------------------------
    DECLARE @Message_invalidParamters NVARCHAR(200) =
        N'Invalid parameters. valid agent job id is required.';

    --------------------------------------------------------------------
    -- Variables
    --------------------------------------------------------------------
        DECLARE 
	        @rowcount  INT = 0,
            @id_newagentjob BIGINT,
            @logmessage NVARCHAR(4000),
            @spreturn INT,
            @scheduletype NVARCHAR(50),
            @status_on_created_recurring NVARCHAR(50),
            @occurs_in_every_minutes INT = 0,
            @script NVARCHAR(500),
            @last_datetime_run DATETIME,
            @jobstatus     NVARCHAR(20),
            @jobname     NVARCHAR(50),
			@foreign_table     NVARCHAR(100),
			@foreign_id     BIGINT,
			@jobrun_name NVARCHAR(200) =  @run_from + @proc
            ;
    --------------------------------------------------------------------
    -- Main processing
    --------------------------------------------------------------------
    BEGIN TRY

        SELECT
            @scheduletype = jobtemplate.scheduletype,
            @occurs_in_every_minutes = jobtemplate.occurs_in_every_minutes,
            @script = jobtemplate.script,
            @status_on_created_recurring = status_on_created_recurring,
            @last_datetime_run = job.datetime_actualrun,
			@jobname = job.jobname,
			@foreign_table = job.foreign_table,
			@foreign_id = job.foreign_id
        FROM srp.agentjobtemplate AS jobtemplate
        INNER JOIN srp.agentjob AS job
            ON jobtemplate.jobname = job.jobname
        WHERE job.id = @id;

        IF @scheduletype IS NULL OR @scheduletype <> 'recurring'
        BEGIN
            SET @returnresult = 'job nature is not a recurring job, no creation required';
            RETURN 0;
        END;


		--at any time, there should be only 1 activated job for the same job name
		IF EXISTS
		(
			SELECT 
			id
			FROM
			srp.agentjob
			WHERE
				jobname = @jobname 
			AND	foreign_table = @foreign_table
			AND foreign_id = @foreign_id
			AND id <> @id
			AND [status] in ( 'activated','running')
		)
		BEGIN
            SET @returnresult = 'there is already job been scheduled and activated, no creation required';
			   RETURN 0;
		END

        ----------------------------------------------------------------
        -- Calculate next run datetime
        ----------------------------------------------------------------
        DECLARE @datetime_nextrun DATETIME =
            DATEADD(MINUTE, @occurs_in_every_minutes, @last_datetime_run);

        ----------------------------------------------------------------
        -- Create recurring agent job
        ----------------------------------------------------------------
        INSERT INTO srp.agentjob
        (
            foreign_id,
            jobname,
            script,
            status,
            datetime_nextrun,
            createdfrom,
            foreign_table,
			remark
        )
        OUTPUT inserted.id INTO @id_agentjob
        SELECT
            currentjob.foreign_id,
            currentjob.jobname,
            script,
            'creating',
            @datetime_nextrun,
            @proc,
            foreign_table,
			CONVERT (NVARCHAR(19),GETDATE(),120) + ' - ' + @jobrun_name + '[start to create and activate]'
        FROM srp.agentjob AS currentjob
        WHERE currentjob.id = @id;

        SET @rowcount = @@ROWCOUNT;

          --retrieve back the job and update 
        -- script - latest job.id 
        -- status 
        SELECT @id_newagentjob = id FROM @id_agentjob
        UPDATE 
         job
        SET
            job.script = REPLACE(
                        job.script,
                        '@agentjob_id = ' + CAST(@id AS NVARCHAR(20)),
                        '@agentjob_id = ' + CAST(@id_newagentjob AS NVARCHAR(20))
            ),
            status = @status_on_created_recurring
         FROM
            srp.agentjob job
         WHERE 
            job.id = @id_newagentjob

        ----------------------------------------------------------------
        -- Audit logging
        ----------------------------------------------------------------
        SET @logmessage = CONCAT(
            N'recurring agent job creation for @id:',
            CAST(@id AS NVARCHAR(10)),
            ', rowcount:',
             CAST(@rowcount AS NVARCHAR(10)),
            ', new job id:',
            CAST(@id_newagentjob AS NVARCHAR(10))
        );
         EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;
         
        --update back to the old job remark----
         SET @jobstatus =
                            CASE 
                                WHEN @rowcount > 0 THEN 
                                    CONCAT(
                                        '[a new recurring job has been created. job id:',
                                        TRY_CAST(@id_newagentjob AS INT),
										']'
                                    )
                                ELSE 
                                    CONCAT(
                                        '[a new recurring job created failed. row count:',
                                        @rowcount,
										']'
                                    )
                            END;

             UPDATE srp.agentjob
            SET
                [remark] = 
					COALESCE ([remark],'')	
					+ CASE WHEN [remark] IS NULL OR [remark] = '' THEN '' ELSE CHAR(13) + CHAR (10) END
					+ CONVERT (NVARCHAR(19),GETDATE(),120) + ' - ' + @jobrun_name + @jobstatus
					,
                datetimelastupdated = sysdatetime()
            WHERE id = @id;        

        SET @spreturn = @id_newagentjob;
        RETURN @rowcount;
    END TRY
    BEGIN CATCH
     IF XACT_STATE() <> 0
        ROLLBACK;

          DECLARE @errormessage NVARCHAR(4000) = ERROR_MESSAGE();
               SET @errormessage = CONCAT(
            'error_message: ', @errormessage,
            ' | error_number=', CAST(ERROR_NUMBER() AS NVARCHAR(10)),
            ' | error_line=',   CAST(ERROR_LINE()   AS NVARCHAR(10)),
            ' | error_proc=',   ISNULL(ERROR_PROCEDURE(), @proc)
        );
        EXEC @spreturn = srp.audit_insertlog @loglevel = @level_error, @procname = @proc, @message = @errormessage;       
        RETURN @spreturn * -1;
    END CATCH; 
END;

GO
