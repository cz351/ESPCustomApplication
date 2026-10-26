USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
/*
Parameters:
    @crawlprojectjob_id
    table [esp].[crawlprojectjob].[id]

Caller:
    agent job
Purpose:

Scenarios:
Notes:
    this is expected a long run job but should less than a minute in 1m records for downstream call
*/

CREATE PROCEDURE [esp].[crawlprojectjob_initialization_full]
(
    @crawlprojectjob_id BIGINT,
    @returnresult       NVARCHAR(200) = NULL OUTPUT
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
    -- Messages
    ------------------------------------------------------------
    DECLARE @Message_invalidParamters NVARCHAR(200) =
        N'Invalid parameters. crawlprojectjob_id cannot be null or <= 0.';

    ------------------------------------------------------------
    -- Variables
    ------------------------------------------------------------
       DECLARE
        @currentsourcelocation BIGINT,
        @spreturn     INT,
        @projectid    BIGINT,
        @projectstatus NVARCHAR(50),
        @logmessage NVARCHAR(4000),
        @rowcount     INT = 0,
        @resetbacklogfromsourcelocation BIT;

      DECLARE 
        @runningstatus_backlog_initialized  NVARCHAR(50) = 'backlog_initialized',
        @runningstatus_started  NVARCHAR(50) = 'index_started',
        @runningstatus_running  NVARCHAR(50) = 'index_running',
        @runningstatus_finished  NVARCHAR(50) = 'index_finished'
        ;


    ------------------------------------------------------------
    -- 1. Validate input
    ------------------------------------------------------------
    IF @crawlprojectjob_id IS NULL OR @crawlprojectjob_id <= 0
    BEGIN
        SET @returnresult = @Message_invalidParamters;
        RETURN -1;
    END;

    ------------------------------------------------------------
    -- 2. Resolve projectid + reset flag (ONCE)
    ------------------------------------------------------------
    SELECT
        @projectid = projectid,
        @resetbacklogfromsourcelocation =
            ISNULL(resetbacklogfromsourcelocation, 0)
    FROM esp.crawlprojectjob
    WHERE id = @crawlprojectjob_id;

    IF @projectid IS NULL
    BEGIN
        SET @returnresult = N'crawlprojectjob_id not found.';
        RETURN -1;
    END;

     SET @logmessage = CONCAT(
            'validation done. proceed to while loop for [esp].[crawlprojectjob_initilization_preparebacklog_sourcelocation].:',
            ', @crawlprojectjob_id:', @crawlprojectjob_id,
             ', @projectid:', @projectid,
            ', rowcount:', @rowcount
        );

        EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;
    ------------------------------------------------------------
    -- 3. Prepare backlog (single transaction)
    ------------------------------------------------------------
    BEGIN TRY
        --BEGIN TRAN prepare_backlog;

        --------------------------------------------------------
        -- 4. Iterate through sourcelocations for this project
        --------------------------------------------------------
        DECLARE cur_sourcelocation CURSOR LOCAL FAST_FORWARD FOR
            SELECT DISTINCT sl.sourcelocation
            FROM esp.crawlprojectjob_sourcelocation AS sl
            WHERE sl.projectid = @projectid
            ORDER BY sl.sourcelocation;

        OPEN cur_sourcelocation;
        FETCH NEXT FROM cur_sourcelocation
            INTO @currentsourcelocation;

        WHILE @@FETCH_STATUS = 0
        BEGIN
             EXEC @spreturn =
                   [esp].[crawlprojectjob_preparebacklog_full]
                    @sourcelocation = @currentsourcelocation,
                    @crawlprojectjob_id   = @crawlprojectjob_id,
                    @returnresult   = @returnresult OUTPUT;

            --EXEC @childspreturncode =
            --    [esp].[crawlprojectjob_initilization_preparebacklog_sourcelocation]
            --        @sourcelocation = @currentsourcelocation,
            --        @resetbacklog   = @resetbacklogfromsourcelocation,
            --        @returnresult   = @returnresult OUTPUT;

            SET @logmessage =
                    N'return from [esp].[crawlprojectjob_preparebacklog_full]. '
                    + N'crawlprojectjob_id=' + CAST(@crawlprojectjob_id AS NVARCHAR(20))
                    + N', sourcelocation='   + CAST(@currentsourcelocation AS NVARCHAR(20))
                    + N', returncode='       + CAST(@spreturn AS NVARCHAR(20));

           EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;

            IF @spreturn < 0
            BEGIN
                SET @returnresult = N'downstream sp call failed. ' + @returnresult;
                RETURN -1;
            END;

           ELSE IF @spreturn = 0
            BEGIN
                SET @returnresult = 'no records created for ' + CAST(@currentsourcelocation AS NVARCHAR(50));
            END;
            SET @rowcount += @spreturn;
            FETCH NEXT FROM cur_sourcelocation
                INTO @currentsourcelocation;
        END;

        CLOSE cur_sourcelocation;
        DEALLOCATE cur_sourcelocation;

        --------------------------------------------------------
        -- 4.1 Update project status
        --------------------------------------------------------
     
        UPDATE 
            [esp].[crawlprojectjob]
        SET
            [runningstatus] = @runningstatus_backlog_initialized,
            [datetimelastupdated] = sysdatetime()
        WHERE
            id=@crawlprojectjob_id;

        UPDATE 
        [esp].[crawlproject]
        SET
        [status] = @runningstatus_backlog_initialized,
        [datetimelastupdated] = sysdatetime()
        WHERE
        [projectid]=@projectid;

         --------------------------------------------------------
        -- 5. Return result
        --------------------------------------------------------
        SELECT
            @rowcount AS returncode,
            @returnresult AS returnresult;

        RETURN @rowcount;
    END TRY
    BEGIN CATCH
        --------------------------------------------------------
        -- Cleanup and rollback
        --------------------------------------------------------
        IF CURSOR_STATUS('local', 'cur_sourcelocation') >= 0
            CLOSE cur_sourcelocation;

        IF CURSOR_STATUS('local', 'cur_sourcelocation') > -3
            DEALLOCATE cur_sourcelocation;

        IF XACT_STATE() <> 0
        ROLLBACK;

        --IF @@TRANCOUNT > 0
        --    ROLLBACK TRAN prepare_backlog;

        --UPDATE 
        --[esp].[crawlproject]
        --SET
        --[status] = 'initialization_failed',
        --[datetimelastupdated] = sysdatetime()
        --WHERE
        --[projectid]=@projectid;

        --------------------------------------------------------
        -- Error logging + SQL Agent failure
        --------------------------------------------------------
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
