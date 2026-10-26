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
CREATE PROCEDURE [esp].[crawlprojectjob_preparebacklog_checkbacklog_sourcelocation]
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
        @projectid BIGINT,
        @logmessage NVARCHAR(4000)
        ;

    BEGIN TRY
        ----------------------------------------------------------------
        -- 1. Check existing backlog
        ----------------------------------------------------------------
         SELECT 
            @projectid = projectid 
         FROM
            [esp].[crawlprojectjob]
         WHERE
            [id] = @crawlprojectjob_id
        AND [status] = 'activated'  
        ;

        IF @projectid IS NULL
        BEGIN
                   SET @returnresult =  'failed. no project found';
                   return -1;
        END 

         SELECT 
           @rowcount = COUNT(id) 
         FROM 
         [esp].[crawlprojectjob_sourcelocation] 
        WHERE 
            sourcelocation = @sourcelocation 
        AND @projectid IS NOT NULL 
        AND  projectid <> @projectid
              
         SET @logmessage =
                N'check active project used for the same source location, '
                + N'crawlprojectjob_id=' + CAST(@crawlprojectjob_id AS NVARCHAR(20))
                + N', rowcount=' + CAST(@rowcount AS NVARCHAR(20))
                + ', projectid=' + CAST(@projectid AS NVARCHAR(20))
                + N', sourcelocation=' +  CAST(@sourcelocation AS NVARCHAR(20))
                ;
          EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;

        SET @returnresult =  'success';
        
        RETURN @rowcount;
    END TRY

    BEGIN CATCH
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
