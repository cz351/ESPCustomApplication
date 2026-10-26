USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

/***********************************************************************
Procedure:
    esp.crawlprojectjob_initilization_preparebacklog_recrawl

Purpose:
    - Prepare recrawl backlog for failed crawl jobs
    - Resume safely using foreign_index_id
    - Compare failed project data with live OTCS state
    - Rebuild folder hierarchy and full paths
    - Insert validated rows into recrawl backlog

Parameters:
    @crawlprojectjob_id BIGINT
    @returnresult       NVARCHAR(200) OUTPUT
***********************************************************************/
CREATE PROCEDURE [esp].[crawlprojectjob_preparebacklog_clearstaging]
(
    @crawlprojectjob_id BIGINT,
    @agentjob_id BIGINT,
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
        @corr_id       UNIQUEIDENTIFIER =  COALESCE(CAST(SESSION_CONTEXT(N'correlationid') AS UNIQUEIDENTIFIER),NEWID()),
        @session_id INT = @@SPID,
        @level_error INT = 1,
        @level_info  INT = 3,
        @level_trace INT = 5;

    EXEC sys.sp_set_session_context @key = N'correlationid', @value = @corr_id;

    --------------------------------------------------------------------
    -- Messages
    --------------------------------------------------------------------
    DECLARE @Message_invalidParamters NVARCHAR(200) =
        N'Invalid parameters. crawlprojectjob_id cannot be null or <= 0.';

    --------------------------------------------------------------------
    -- Working variables
    --------------------------------------------------------------------
    DECLARE 
            @spreturn     INT,
            @rowcount INT = 0,
            @projectid BIGINT;

    --------------------------------------------------------------------
    -- Resolve crawl project context
    --------------------------------------------------------------------
    SELECT
        @projectid = projectid  
    FROM esp.crawlprojectjob
    WHERE id = @crawlprojectjob_id;

    IF @projectid IS NULL
    BEGIN
        SET @returnresult = N'crawlprojectjob_id not found.';
        RETURN -1;
    END;

    --------------------------------------------------------------------
    -- Main processing
    --------------------------------------------------------------------
    BEGIN TRY
        DELETE FROM [esp].[staging_crawlprojectjob_backlog] 
        WHERE
            [crawlprojectjob_id] = @crawlprojectjob_id
        AND [foreign_agentjob_id] = @agentjob_id
        AND [projectid] = @projectid
        AND [session_id] = @session_id
       
       SET @rowcount = @@ROWCOUNT

        DELETE FROM [esp].[staging_crawlprojectjob_backlog_folder] 
        WHERE
            [crawlprojectjob_id] = @crawlprojectjob_id
        AND [session_id] = @session_id

        SET @rowcount = @rowcount + @@ROWCOUNT
        SET @returnresult = 'done'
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
