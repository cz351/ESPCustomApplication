USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE PROCEDURE [srp].[agentjob_runjobrecovery]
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
        @jobstatus     NVARCHAR(100),
        @job_claimed   BIT,
        @jobrunning_threshold_in_minutes INT = 10,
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
    SET @logmessage = 'Agent job - job recovery started.';
    EXEC srp.audit_insertlog @level_info, @proc, @logmessage;

    ------------------------------------------------------------
    -- Main loop
    ------------------------------------------------------------
    WHILE 1 = 1
    BEGIN
        SET @id = NULL;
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

            UPDATE runningAgentJob
            SET
                status = N'aborted',
                datetimelastupdated = sysdatetime(),
                correlation_id = @corr_id,
				[remark] = 
					COALESCE ([remark],'')	
					+ CASE WHEN [remark] IS NULL OR [remark] = '' THEN '' ELSE CHAR(13) + CHAR (10) END
					+ CONVERT (NVARCHAR(19),GETDATE(),120) + ' - ' + @jobrun_name
					+ '[start to end][aborted]'
            OUTPUT
                inserted.id,
                inserted.script
            INTO #jobpicked (id, script)
            FROM
            (
                SELECT TOP (1) *
                FROM srp.agentjob WITH (UPDLOCK, READPAST)
                WHERE status = N'running'
                AND DATEDIFF(MINUTE,datetime_actualrun, sysdatetime()) >  @jobrunning_threshold_in_minutes
                ORDER BY datetime_actualrun ASC
            ) runningAgentJob;

            SELECT @id = id FROM #jobpicked;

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
            SET @logmessage = CONCAT('job recovery - Picked job id=', @id);
            EXEC srp.audit_insertlog @level_info, @proc, @logmessage;

            ----------------------------------------------------
           EXEC @returncode =
                [srp].[agentjob_create_recoveryjob]
				    @run_from = @jobrun_name,
                    @id = @id,
                    @returnresult   = @returnresult OUTPUT;

             ----------------------------------------------------------------
                -- Audit logging
             ----------------------------------------------------------------

             SET @logmessage = CONCAT(
                N'return from [srp].[agentjob_create_recoveryjob], job id:',
                CAST(@id AS NVARCHAR(10)),
                ' returnresult:',
                @returnresult,
                ', rowcount:',
                @returncode
             );

            EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;	

            ----------------------------------------------------
            -- Determine result
            ----------------------------------------------------
           SET @jobstatus =
                            CASE 
                                WHEN @returncode >= 0 THEN 
                                    CONCAT(
                                        '[job has been recovered.recovery job id:',
                                        TRY_CAST(@returnresult AS INT),
										']'
                                    )
                                ELSE 
                                    CONCAT(
                                        '[job recovery failed. returnresult:',
                                        @returnresult,
										']'
                                    )
                            END;


            ----------------------------------------------------
            -- UPDATE RESULT (short transaction)
            ----------------------------------------------------
            UPDATE srp.agentjob
            SET
				[remark] = 
					COALESCE ([remark],'')	
					+ CASE WHEN [remark] IS NULL OR [remark] = '' THEN '' ELSE CHAR(13) + CHAR (10) END
					+ CONVERT (NVARCHAR(19),GETDATE(),120) + ' - ' + @jobrun_name
					+ @jobstatus
					,
                datetimelastupdated = sysdatetime()
            WHERE id = @id;        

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
            WAITFOR DELAY '00:00:01';   --  prevent busy loop
            CONTINUE;
        END CATCH;        
    END
            SET @logmessage = 'Agent job - job recovery end.';
            EXEC srp.audit_insertlog @level_info, @proc, @logmessage;
END;

GO
