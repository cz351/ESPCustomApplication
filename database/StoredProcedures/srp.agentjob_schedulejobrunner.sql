USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE PROCEDURE [srp].[agentjob_schedulejobrunner]
(
	@run_from NVARCHAR(100) = '',
    @returnresult NVARCHAR(200) = NULL OUTPUT
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    ------------------------------------------------------------
    -- Context & logging
    ------------------------------------------------------------
    DECLARE
        @proc          SYSNAME = OBJECT_SCHEMA_NAME(@@PROCID) + '.' + OBJECT_NAME(@@PROCID),
        @corr_id       UNIQUEIDENTIFIER = NEWID(),
        @logmessage    NVARCHAR(4000),
        @spreturn      INT,
        @level_error   INT = 1,
        @level_info    INT = 3,
        @level_trace    INT = 5;

    EXEC sys.sp_set_session_context N'correlationid', @corr_id;

    ------------------------------------------------------------
    -- Working variables
    ------------------------------------------------------------
    DECLARE
        @id            INT,
        @script        NVARCHAR(MAX),
        @returncode    INT,
        @jobstatus     NVARCHAR(20),
        @job_claimed   BIT,
		@jobrun_name NVARCHAR(200) =  @run_from + @proc
		;

    ------------------------------------------------------------
    -- Temp table
    ------------------------------------------------------------
    IF OBJECT_ID('tempdb..#jobpicked') IS NULL
    BEGIN
        CREATE TABLE #jobpicked
        (
            id     INT,
            script NVARCHAR(MAX)
        );
    END;

    ------------------------------------------------------------
    -- Start log
    ------------------------------------------------------------
    SET @logmessage = @jobrun_name +  '[scheduled job runner started.]';
    EXEC srp.audit_insertlog @level_info, @proc, @logmessage;

    ------------------------------------------------------------
    -- Main loop
    ------------------------------------------------------------
    WHILE 1 = 1
    BEGIN
        SET @id = NULL;
        SET @script = NULL;
        SET @returncode = NULL;
        SET @returnresult = NULL;
        SET @jobstatus = NULL;
        SET @job_claimed = 0;

        BEGIN TRY
            ----------------------------------------------------
            -- CLAIM JOB (short transaction only)
            ----------------------------------------------------
            BEGIN TRAN;

            TRUNCATE TABLE #jobpicked;

            --it was,
                UPDATE activatedAgentJob
            SET
                status = N'running',
                datetimelastupdated = sysdatetime(),
                datetime_actualrun = sysdatetime(),
                correlation_id = @corr_id,
				[remark] = 
					COALESCE ([remark],'')	
					+ CASE WHEN [remark] IS NULL OR [remark] = '' THEN '' ELSE CHAR(13) + CHAR (10) END
					+ CONVERT (NVARCHAR(19),GETDATE(),120) + ' - ' + @jobrun_name
					+ '[start to run]'
            OUTPUT
                inserted.id,
                inserted.script
            INTO #jobpicked (id, script)
            FROM
            (
                SELECT TOP (1) *
                FROM srp.agentjob WITH (UPDLOCK, READPAST)
                WHERE status = N'activated'
                AND (datetime_nextrun <= sysdatetime() OR datetime_nextrun IS NULL)
                ORDER BY datetimecreated ASC
            ) activatedAgentJob;

            SELECT @id = id, @script = script FROM #jobpicked;

            IF @id IS NOT NULL
                SET @job_claimed = 1;

            COMMIT TRAN;  -- Keep transaction short

            ----------------------------------------------------
            -- No job → backoff
            ----------------------------------------------------
            IF @id IS NULL
            BEGIN
                WAITFOR DELAY '00:00:05';  -- backoff
                BREAK;
            END;

            ----------------------------------------------------
            -- Log claim
            ----------------------------------------------------
            SET @logmessage = CONCAT('Picked job id=', @id);
            EXEC srp.audit_insertlog @level_info, @proc, @logmessage;

            ----------------------------------------------------
            -- Validate script
            ----------------------------------------------------
            IF srp.fn_validate_exec_script(@script) = 0
            BEGIN
                UPDATE srp.agentjob
                SET
                    status = N'blocked',
                    scriptreturnresult = N'Unsafe script detected',
                    datetimelastupdated = SYSDATETIME(),
					[remark] = 
					COALESCE ([remark],'')	
					+ CASE WHEN [remark] IS NULL OR [remark] = '' THEN '' ELSE CHAR(13) + CHAR (10) END
					+ CONVERT (NVARCHAR(19),GETDATE(),120) + ' - ' + @jobrun_name
					+ '[start to run][blocked]'
                WHERE id = @id;

                CONTINUE;
            END;

            ----------------------------------------------------
            -- EXECUTE (no transaction)
            ----------------------------------------------------
            EXEC sp_executesql
                @script,
                N'@returncode INT OUTPUT, @returnresult NVARCHAR(200) OUTPUT',
                @returncode OUTPUT,
                @returnresult OUTPUT;

                SET @logmessage = CONCAT(
                    N'Job script execution finished. ',
                    N', id:', @id,
                    N', returncode:', @returncode,
                    N', result:', @returnresult
                );

           EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;	

            ----------------------------------------------------
            -- Determine result
            ----------------------------------------------------
            SET @jobstatus =
                CASE WHEN @returncode >= 0 THEN N'completed'
                     ELSE N'failed'
                END;

            ----------------------------------------------------
            -- UPDATE RESULT (short transaction)
            ----------------------------------------------------
            BEGIN TRAN;

            UPDATE srp.agentjob
            SET
                status = @jobstatus,
                scriptreturncode = @returncode,
                scriptreturnresult = @returnresult,
                datetimelastupdated = SYSDATETIME(),
				[remark] = 
					COALESCE ([remark],'')	
					+ CASE WHEN [remark] IS NULL OR [remark] = '' THEN '' ELSE CHAR(13) + CHAR (10) END
					+ CONVERT (NVARCHAR(19),GETDATE(),120) + ' - ' + @jobrun_name
					+ '[start to end][logic end]'
            WHERE id = @id;

            COMMIT TRAN;

            ----------------------------------------------------
            -- Log result
            ----------------------------------------------------
            SET @logmessage = CONCAT(
                'Job completed. id=', @id,
                ', status=', @jobstatus,
                ', returncode=', @returncode
            );

            EXEC srp.audit_insertlog @level_info, @proc, @logmessage;

        END TRY
        BEGIN CATCH

            ----------------------------------------------------
            -- SAFE rollback
            ----------------------------------------------------
            IF XACT_STATE() <> 0
                ROLLBACK;

            DECLARE @errormessage NVARCHAR(4000);

            SELECT @errormessage = CONCAT(
                'error_message: ', ERROR_MESSAGE(),
                ' | error_number=', ERROR_NUMBER(),
                ' | error_line=', ERROR_LINE(),
                ' | error_proc=', ISNULL(ERROR_PROCEDURE(), @proc),
                ' | xact_state=', XACT_STATE()
            );

            EXEC srp.audit_insertlog @level_error, @proc, @errormessage;

            ----------------------------------------------------
            -- Mark job exception
            ----------------------------------------------------
            IF @id IS NOT NULL
            BEGIN
                UPDATE srp.agentjob
                SET status = N'exception',
                    scriptreturnresult = @errormessage,
                    datetimelastupdated = SYSDATETIME(),
					[remark] = 
					COALESCE ([remark],'')	
					+ CASE WHEN [remark] IS NULL OR [remark] = '' THEN '' ELSE CHAR(13) + CHAR (10) END
					+ CONVERT (NVARCHAR(19),GETDATE(),120) + ' - ' + @jobrun_name
					+ '[start to end][exception]'
                WHERE id = @id;
            END;

            WAITFOR DELAY '00:00:01';   --  prevent busy loop
            CONTINUE;

        END CATCH;

        ----------------------------------------------------
        -- Recurring job
        ----------------------------------------------------
        IF @job_claimed = 1
        BEGIN
            EXEC @returncode = srp.agentjob_create_recurringjob
				@run_from = @jobrun_name,
                @id = @id,
                @returnresult = @returnresult OUTPUT;

                 SET @logmessage = CONCAT(
                N'[srp].[agentjob_create_recurringjob] execution finished. ',
                N', id:', @id,
                N', returncode:', @returncode,
                N', result:', @returnresult
            );
           EXEC @spreturn = srp.audit_insertlog @loglevel = @level_info, @procname = @proc, @message = @logmessage;  
           set @returnresult = 'Agent job - scheduled job runner ended.'
        END
    END
END;

GO
