USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

/*
Parameters:
    @projectid
        D1 Project ID defined upon project creation by Pingar

Caller:
    OTCrawler.exe
        - Invoked when the "Reset" button is clicked in the UI

Purpose:
    Enqueues a reset job for the specified project.

Notes:
    - This procedure does NOT perform the reset directly
    - It atomically marks the project as "resetting"
    - It enqueues a SQL Agent job to run:
          esp.crawlprojectjob_resetjob
*/

CREATE PROCEDURE [esp].[crawlprojectjob_reset]
(
    @projectid     BIGINT,
    @returnresult  NVARCHAR(200) = NULL OUTPUT
)
AS
BEGIN
    SET NOCOUNT ON;
     ------------------------------------------------------------
    -- Context & logging
    ------------------------------------------------------------
    DECLARE
        @proc          SYSNAME = OBJECT_SCHEMA_NAME(@@PROCID) + '.' + OBJECT_NAME(@@PROCID),
        @corr_id       UNIQUEIDENTIFIER =  COALESCE(CAST(SESSION_CONTEXT(N'correlationid') AS UNIQUEIDENTIFIER),NEWID()),
        @level_error INT = 1,
        @level_info  INT = 3,
        @level_trace INT = 5;

    EXEC sys.sp_set_session_context @key = N'correlationid', @value = @corr_id;
    
    ------------------------------------------------------------
    -- Messages & Variables
    ------------------------------------------------------------
    DECLARE @Message_invalidParameters NVARCHAR(200) =
        N'Invalid parameters. projectid cannot be null or <= 0.';

    DECLARE @Message_projectIsResetting NVARCHAR(200) =
        N'Project reset job has already been submitted or is currently in progress.';

    DECLARE 
	    @rowcount  INT = 0, 
        @logmessage NVARCHAR(4000),
        @spreturn INT,
        @projectstatus NVARCHAR(20),
        @script_resetproject NVARCHAR(4000),
        @status_resetting NVARCHAR(20) = N'resetting',
        @agentjobname_resetproject NVARCHAR(20) = N'reset_pingar_project'
        ;
    ------------------------------------------------------------
    -- Validate input
    ------------------------------------------------------------
    IF @projectid IS NULL OR @projectid <= 0
    BEGIN
        SET @returnresult = @Message_invalidParameters;
        RETURN -1;
    END;

    ------------------------------------------------------------
    -- Check current project status
    ------------------------------------------------------------
    SELECT
        @projectstatus = [status]
    FROM esp.crawlproject
    WHERE projectid = @projectid;
    SET @rowcount = @@ROWCOUNT;

     SET @logmessage = CONCAT (
                            N'query esp.crawlproject table',
                            ',projectid:', CAST(@projectid AS NVARCHAR(10)),
                            ',projectstatus:', CAST(@projectstatus AS NVARCHAR(10)),
                            ',rowcount:', @rowcount
                            );
     EXEC srp.audit_insertlog @loglevel = @level_info,  @procname = @proc,  @message = @logmessage;

    IF @projectstatus = @status_resetting
    BEGIN
        SET @returnresult = @Message_projectIsResetting;
        RETURN 0;
    END;

    ------------------------------------------------------------
    -- Atomically mark project as resetting and enqueue job
    ------------------------------------------------------------
    BEGIN TRY
        SELECT 
            @script_resetproject =  REPLACE(script, '{projectid}', CAST(@projectid AS NVARCHAR(20)))
        FROM
            [srp].[agentjobtemplate]
        WHERE
            jobname = @agentjobname_resetproject   

        UPDATE esp.crawlproject
        SET
            [status]              = @status_resetting,
            datetimelastupdated = SYSDATETIME()
        WHERE projectid = @projectid
          AND status <> @status_resetting;

        IF @@ROWCOUNT = 0
        BEGIN
            SET @returnresult = @Message_projectIsResetting;
            RETURN 0;
        END;

        INSERT INTO srp.agentjob
        (
            foreign_id,
            jobname,
            script,
            status,
            createdfrom,
            foreign_table,
            datetime_nextrun
        )
        VALUES
        (
            @projectid,
            @agentjobname_resetproject,
            @script_resetproject,
            N'activated',
            @proc,
            'esp.crawlproject',
            SYSDATETIME()                          
        );

          SET @rowcount = @@ROWCOUNT;
          SET @logmessage = CONCAT (
                            N'project reset request done. created reset job to agentjob',
                            ',projectid:', CAST(@projectid AS NVARCHAR(10)),
                            ',projectstatus:', CAST(@projectstatus AS NVARCHAR(10)),
                            ',rowcount:', @rowcount,
                            ',agentjob id::', SCOPE_IDENTITY()
                            );
            EXEC srp.audit_insertlog @loglevel = @level_info,  @procname = @proc,  @message = @logmessage;

        IF @rowcount = 1
            SET @returnresult = N'A reset job [project_reset] has been created.';
        ELSE
            SET @returnresult = N'No reset job was created.';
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
