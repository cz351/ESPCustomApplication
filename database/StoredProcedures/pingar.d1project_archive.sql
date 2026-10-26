USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

/*
Parameters:
    N/A

Caller:
    SQL Agent Job
        - Repeatedly invoked every interval to check existing D1 Projects
        - Eventually refreshes [esp].[prepare_projectjob_transactiondetail]

Purpose:
    - Traverse [Workspace].[dbo].[Project] to retrieve all Project IDs
    - Execute [esp].[projectjob_transactiondetail_insert] for each project
*/

CREATE PROCEDURE [pingar].[d1project_archive]
(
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

    ------------------------------------------------------------
    -- Messages
    ------------------------------------------------------------
    DECLARE @Message_childSpError NVARCHAR(50) =
        N'Child sp failed to execute for project id: ';

    ------------------------------------------------------------
    -- Variables
    ------------------------------------------------------------
    DECLARE 
        @spreturn  INT, 
        @rowcount INT = 0,
        @projectcount INT = 0;

    DECLARE @projectid BIGINT;

    ------------------------------------------------------------
    -- Traverse all D1 projects
    ------------------------------------------------------------
    BEGIN TRY
        DECLARE project_cursor CURSOR LOCAL FAST_FORWARD FOR
            SELECT
                pj.Id              AS projectid
            FROM [Workspace].[dbo].[Project] pj
            LEFT JOIN sys.databases sysd
                ON sysd.name = CONCAT(N'project-', pj.Id)
            WHERE sysd.database_id IS NULL
            ORDER BY pj.Id;

        OPEN project_cursor;
        FETCH NEXT FROM project_cursor INTO @projectid;

        WHILE @@FETCH_STATUS = 0
        BEGIN
            SET @spreturn = 0;

            EXEC @spreturn =
                esp.projectjob_transactiondetail_archive
                    @projectid     = @projectid,
                    @returnresult  = @returnresult OUTPUT;

            IF @spreturn < 0
            BEGIN
                SET @returnresult =
                    N'downstream call failed. ' + @returnresult;

                THROW 50001, @returnresult, 1;
            END;

            FETCH NEXT FROM project_cursor INTO @projectid;
        END;

        SET @rowcount = @rowcount + @spreturn;
        SET @projectcount = @projectcount + 1;
        CLOSE project_cursor;
        DEALLOCATE project_cursor;

        --------------------------------------------------------
        -- Success logging
        --------------------------------------------------------
        SET @returnresult =
            CONCAT('Job Completed.project count:', 
                    @projectcount,
                    ' row count:',
                    @rowcount
                    );

        EXEC [srp].[audit_insertlog]
                @loglevel      = @level_info,
                @message       = @returnresult,
                @procname      = @proc;

        RETURN @rowcount;
    END TRY
    BEGIN CATCH
     IF XACT_STATE() <> 0
        ROLLBACK;
        --------------------------------------------------------
        -- Cleanup and error handling
        --------------------------------------------------------
        IF CURSOR_STATUS('local', 'project_cursor') >= 0
            CLOSE project_cursor;

        IF CURSOR_STATUS('local', 'project_cursor') > -3
            DEALLOCATE project_cursor;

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
