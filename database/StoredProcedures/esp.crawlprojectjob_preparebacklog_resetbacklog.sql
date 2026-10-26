USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

/***********************************************************************
Parameters:
    - @SourceLocation : Folder NodeID (passed from parent SP)

Who calls this:
    - Executed only within
      [esp].[crawlprojectjob_initilization_preparebacklog]

Purpose:
    - Retrieve nested child file items from OTCS DB
    - Populate [esp].[crawlprojectjob_backlog]
    - Only include SubType: Document, Email, Wiki (144, 749, 5573)

Scenarios:
    - Exists + resetbacklog = 1 → delete + reload
    - Exists + resetbacklog = 0 → skip
    - Not exists               → insert

Noes:

-- Lock escalation
    SELECT *
    FROM sys.dm_tran_locks
    WHERE resource_type = 'OBJECT'
      AND resource_associated_entity_id = OBJECT_ID('esp.crawlprojectjob_backlog');

-- Fragmentation
    SELECT *
    FROM sys.dm_db_index_physical_stats
        (DB_ID(), OBJECT_ID('esp.crawlprojectjob_backlog'), NULL, NULL, 'SAMPLED');

***********************************************************************/
CREATE PROCEDURE [esp].[crawlprojectjob_preparebacklog_resetbacklog]
(
    @crawlprojectjob_id BIGINT,
    @sourcelocation BIGINT,
    @returnresult   NVARCHAR(200) = NULL OUTPUT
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
    -- Messages
    --------------------------------------------------------------------

   --------------------------------------------------------------------
    -- Working variables
    --------------------------------------------------------------------
       DECLARE
        @spreturn     INT,
        @rowcount INT = 0,
        @logmessage NVARCHAR(4000)
        ;

    BEGIN TRY
        ----------------------------------------------------------------
        -- 1. Check existing backlog
        ----------------------------------------------------------------
        SELECT
            @rowcount = COUNT(*)
        FROM [esp].[crawlprojectjob_backlog]
        WHERE sourcelocation = @sourcelocation;


          IF EXISTS
          (
              SELECT 1
              FROM esp.crawlprojectjob_sourcelocation sl_active
              JOIN esp.crawlprojectjob cj_active
                  ON cj_active.projectid = sl_active.projectid
              WHERE sl_active.sourcelocation = @sourcelocation
                AND cj_active.status = 'activated'
                AND cj_active.id <> @crawlprojectjob_id
          )
          BEGIN
             SET @logmessage =
                        'source location is used by other active project.'
                        +',source location=' + CAST(@sourcelocation AS NVARCHAR(20))
                    ;
              EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;
          END


        ----------------------------------------------------------------
        -- 2. Delete existing backlog 
        ----------------------------------------------------------------
        IF @rowcount > 0
        BEGIN        
               --avoid table lock
               WHILE 1 = 1
                BEGIN
                    DELETE TOP (10000)
                    FROM esp.crawlprojectjob_backlog
                    WHERE sourcelocation = @sourcelocation;
                    
                    IF @@ROWCOUNT = 0 BREAK;
                    SET @rowcount = @rowcount + @@ROWCOUNT;
                END;

                    SET @logmessage =
                        N'delete backlog done.'
                        +',row affected:' + CAST(@rowcount AS NVARCHAR(20)) 
                        +',source location=' + CAST(@sourcelocation AS NVARCHAR(20))
                    ;

              EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;
     
             SET @returnresult = 'reset done'
        END
        ELSE SET @returnresult = 'no data required reset'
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
END

GO
