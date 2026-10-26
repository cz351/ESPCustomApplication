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
CREATE PROCEDURE [srp].[agentjob_create_recoveryjob]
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

    EXEC sys.sp_set_session_context @key = N'correlationid', @value = @corr_id;

    --------------------------------------------------------------------
    -- Variables
    --------------------------------------------------------------------
        DECLARE 
	        @rowcount  INT = 0,
            @new_job_id INT,
            @logmessage NVARCHAR(4000),
            @spreturn INT,
            @scheduletype NVARCHAR(50),
			--@job_recovery_remark NVARCHAR(50) = 'job recovered from  job id:' + CAST(@id AS NVARCHAR(10)),
			@jobrun_name NVARCHAR(200) =  @run_from + @proc
            ;
    --------------------------------------------------------------------
    -- Main processing
    --------------------------------------------------------------------
    BEGIN TRY

        SELECT
            @scheduletype = jobtemplate.scheduletype
        FROM srp.agentjobtemplate AS jobtemplate
        INNER JOIN srp.agentjob AS job
            ON jobtemplate.jobname = job.jobname
        WHERE job.id = @id;


        IF @scheduletype IS NULL
        BEGIN
            SET @returnresult = CONCAT('Invalid or missing job for id=', @id);
            RETURN -1;
        END;

        ELSE IF @scheduletype = 'onetime'
        BEGIN
           --one time job
           --duplicated the 'aborted' job
            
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
             SELECT
                currentjob.foreign_id,
                currentjob.jobname,
                currentjob.script,
                'activated',
				sysdatetime(),
                --currentjob.datetime_nextrun,
                @proc,
                currentjob.foreign_table,		
				CONVERT (NVARCHAR(19),GETDATE(),120) + ' - ' + @jobrun_name + '[start to create and activate]'
            FROM srp.agentjob AS currentjob
            WHERE currentjob.id = @id;

            SET @rowcount = @@ROWCOUNT;

            IF @rowcount = 1
                SET @new_job_id = SCOPE_IDENTITY();
            ELSE
                SET @new_job_id = NULL;

            SET @returnresult = CAST(@new_job_id AS NVARCHAR(50));
            RETURN @rowcount;
        END;

        --recurring job

         EXEC @spreturn =
                   [srp].[agentjob_create_recurringjob]
				    @run_from = @jobrun_name,
                    @id = @id,
                    @returnresult   = @returnresult OUTPUT;

        ----------------------------------------------------------------
        -- Audit logging
        ----------------------------------------------------------------
            SET @logmessage = CONCAT(
                N'return from [srp].[agentjob_create_recurringjob], job id:',
                CAST(@id AS NVARCHAR(10)),
                ' returnresult:',
                @returnresult,
                ', rowcount:',
                @spreturn
             );

         EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;			
        RETURN @spreturn;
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
