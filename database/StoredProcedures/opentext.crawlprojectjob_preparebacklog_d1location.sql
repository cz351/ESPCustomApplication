USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

/***********************************************************************
[260623] no more self LinkedServer to mitigate long running query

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
CREATE PROCEDURE [opentext].[crawlprojectjob_preparebacklog_d1location]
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
    DECLARE @Message_invalidParamters NVARCHAR(200) =
        N'Invalid parameters. crawlprojectjob_id is required.';

    DECLARE @Message_norecord NVARCHAR(200) =
        N'No record to insert';

    --------------------------------------------------------------------
    -- Working variables
    --------------------------------------------------------------------
    DECLARE 
	    @rowcount  INT = 0,
        @maxfolderdepth INT = 100,
        @last_indexid INT = 0,
        @projectid BIGINT,
        @logmessage NVARCHAR(4000),
        @spreturn INT
        ;

 --------------------------------------------------------------------
    -- Main processing
    --------------------------------------------------------------------
    BEGIN TRY       
         --------------------------------------------------------------------
                -- 2. Distinct parent folders
                --------------------------------------------------------------------
                CREATE TABLE #distinct_folders
                (
                   sourcelocation    BIGINT NULL,
                    folderid BIGINT NOT NULL,
                    PRIMARY KEY (folderid)
                );

                --------------------------------------------------------------------
                -- 3. Folder tree (bottom-up traversal)
                --------------------------------------------------------------------
                CREATE TABLE #folder_tree
                (
                    sourcelocation    BIGINT NULL,
                    startfolderid BIGINT NOT NULL,
                    folderid      BIGINT NOT NULL,
                    parentid      BIGINT NULL,
                    foldername    NVARCHAR(255),
                    lvl           INT NOT NULL,
                    PRIMARY KEY CLUSTERED (startfolderid, folderid)
                );

                --------------------------------------------------------------------
                -- 4. Final folder paths
                --------------------------------------------------------------------
                CREATE TABLE #paths
                (
                    folderid   BIGINT NOT NULL
                        PRIMARY KEY,
                    folderpath NVARCHAR(MAX)
                );
      
         
                    --------------------------------------------------------------------
                    -- Capture distinct parent folders
                    -- parentid will not be the same event sourcelocation is different
                    --------------------------------------------------------------------
                    --re-crawl version
                    --INSERT INTO #distinct_folders (folderid,sourcelocation)
                    --SELECT DISTINCT parentid,sourcelocation
                    --FROM [esp].[staging_crawlprojectjob_backlog]
                    --WHERE 
                    --      parentid IS NOT NULL
                    -- AND parentid > 0
                    -- AND [session_id] =  @session_id
                    --;

                    --full-crawl version
                    --  INSERT INTO #distinct_folders (folderid)
                    --SELECT DISTINCT parentid
                    --FROM #distinct_doc_nodes
                    --WHERE parentid IS NOT NULL
                    --  AND parentid > 0;

                    INSERT INTO #distinct_folders (folderid,sourcelocation)
                    SELECT parentid, sourcelocation
                    FROM [esp].[staging_crawlprojectjob_backlog]
                    WHERE 
                     [crawlprojectjob_id] = @crawlprojectjob_id
                    AND [parentid] IS NOT NULL
                    AND [parentid] > 0
                    AND [session_id] = @session_id
                    AND foreign_agentjob_id = @agentjob_id
                    GROUP BY parentid, sourcelocation;


                     SET @rowcount = @@ROWCOUNT;
                     SET @logmessage = CONCAT (
                                            N'Insert into #distinct_folders. @crawlprojectjob_id:', 
                                            CAST(@crawlprojectjob_id AS NVARCHAR(10)),
                                            ' rowcount:',CAST(@rowcount AS NVARCHAR(10))
                                            );
                     
                     EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;			

                    --------------------------------------------------------------------
                    -- Seed folder tree
                    --------------------------------------------------------------------
                    INSERT INTO #folder_tree
                    (
                        sourcelocation,
                        startfolderid,
                        folderid,
                        parentid,
                        foldername,
                        lvl
                    )
                    SELECT
                        df.sourcelocation,
                        df.folderid,
                        dt.DataID,
                        dt.ParentID,
                        CASE
                            WHEN dt.DataID = df.sourcelocation
                                THEN CAST(df.sourcelocation AS NVARCHAR(100))
                            ELSE dt.Name
                        END,
                        1
                    FROM #distinct_folders AS df
                    --INNER JOIN [csdb].[otcs].[DTree] AS dt [QA/Prod]
                    INNER JOIN [OTCS].[otcs].[DTree] AS dt 
                        ON dt.DataID = df.folderid
                       AND dt.Deleted = 0;

                    SET @rowcount = @@ROWCOUNT;

                    SET @logmessage = CONCAT (
                                            N'Insert into #folder_tree. @crawlprojectjob_id:', 
                                            CAST(@crawlprojectjob_id AS NVARCHAR(10)),
                                            ' rowcount:',CAST(@rowcount AS NVARCHAR(10))
                                            );
                    EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;			

                    --------------------------------------------------------------------
                    -- Index to optimize folder tree lookups
                    --------------------------------------------------------------------
                    CREATE NONCLUSTERED INDEX IX_folder_tree_lookup
                        ON #folder_tree (startfolderid, folderid);

                    --------------------------------------------------------------------
                    -- Recursive traversal up the folder hierarchy
                    --------------------------------------------------------------------
                    WHILE 1 = 1
                    BEGIN
                        INSERT INTO #folder_tree
                        (
                            sourcelocation,
                            startfolderid,
                            folderid,
                            parentid,
                            foldername,
                            lvl
                        )
                        SELECT
                            ft.sourcelocation,
                            ft.startfolderid,
                            p.DataID,
                            p.ParentID,
                            CASE
                                WHEN p.DataID = ft.sourcelocation
                                    THEN CAST(ft.sourcelocation AS NVARCHAR(100))
                                ELSE p.Name
                            END,
                            ft.lvl + 1
                        FROM #folder_tree AS ft
                        --LEFT JOIN [csdb].[otcs].[DTree] AS p  [QA/Prod]
                        --LEFT JOIN [OTCS].[otcs].[DTree] AS p  
                        --folders been deleted at otcs will excluded. w.m, 20260928
                        INNER JOIN [OTCS].[otcs].[DTree] AS p  
                            ON p.DataID = ft.parentid
                           AND p.Deleted = 0
                        LEFT JOIN #folder_tree AS existing
                            ON existing.startfolderid = ft.startfolderid
                           AND existing.folderid     = p.DataID
                        WHERE existing.folderid IS NULL
                          AND ft.folderid <> ft.sourcelocation
                          AND ft.lvl <= @maxfolderdepth;       -- recursion limit

                         SET @rowcount = @@ROWCOUNT;
                         SET @logmessage = CONCAT (
                                                N' INSERT INTO #folder_tree for recursive traversal. row affected:', 
                                                CAST(@rowcount AS NVARCHAR(10)),
                                                ', @maxfolderdepts:', CAST(@maxfolderdepth AS NVARCHAR(10)),
                                                '@crawlprojectjob_id:',  CAST(@crawlprojectjob_id AS NVARCHAR(10))
                                            );
                        EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;			
                        IF @rowcount = 0
                            BREAK;
                    END;

                    --------------------------------------------------------------------
                    -- Build full folder paths
                    --------------------------------------------------------------------
                    INSERT INTO [esp].[staging_crawlprojectjob_backlog_folder] 
                        (
                            [crawlprojectjob_id],
                            [session_id],
                            [folderid], 
                            [folderpath]
                        )
                    SELECT
                        @crawlprojectjob_id,
                        @session_id,
                        startfolderid,
                        STRING_AGG(foldername, '\')
                            WITHIN GROUP (ORDER BY lvl DESC)
                    FROM #folder_tree
                    GROUP BY startfolderid;

                     SET @rowcount = @@ROWCOUNT;

                     SET @logmessage = CONCAT (
                                            N' INSERT INTO #paths. row affected:', CAST(@rowcount AS NVARCHAR(10)),
                                            '@crawlprojectjob_id:',  CAST(@crawlprojectjob_id AS NVARCHAR(10))
                                        );
                    EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;			
                    
                    set @returnresult = 'folder staging created'
                    return @rowcount;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK TRAN;

        DROP TABLE IF EXISTS #distinct_folders;
        DROP TABLE IF EXISTS #folder_tree;
        DROP TABLE IF EXISTS #paths; 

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
