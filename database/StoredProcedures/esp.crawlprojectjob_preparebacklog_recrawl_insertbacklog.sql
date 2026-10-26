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
CREATE PROCEDURE [esp].[crawlprojectjob_preparebacklog_recrawl_insertbacklog]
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
    DECLARE @Message_norecord NVARCHAR(200) =
        N'No record to insert';

    --------------------------------------------------------------------
    -- Working variables
    --------------------------------------------------------------------
       DECLARE
        @spreturn     INT,
        @rowcount INT = 0,
        @logmessage NVARCHAR(4000),
        @last_indexid INT = 0
        ;

    --------------------------------------------------------------------
    -- Main processing
    --------------------------------------------------------------------
    BEGIN TRY       
                    --batch insertion script included as well----
                    --uncomment it out just in case------


                    ----DECLARE @BatchSize        INT     = 10000;     -- Tune: 2000–10000
                    ----DECLARE @last_otdataid    BIGINT  = 0;        -- Cursor inside temp set
                    ----DECLARE @rows_inserted   INT     = 0;
                    ----DECLARE @max_foreign_id  BIGINT  = NULL;

                    ----WHILE 1 = 1
                    ----        BEGIN
                    ----            BEGIN TRAN;

                    ----            INSERT INTO esp.crawlprojectjob_backlog_recrawl
                    ----            (
                    ----                correlation_id,
                    ----                foreign_index_id,
                    ----                sourcelocation,
                    ----                otdataid,
                    ----                otsubtype,
                    ----                otdataname,
                    ----                otversion,
                    ----                otancestor,
                    ----                otfilelength,
                    ----                otdatetimecreated,
                    ----                otdatetimelastupdated,
                    ----                parentid,
                    ----                sourcelocation_from_project,
                    ----                filelength_from_project,
                    ----                textlength_from_project,
                    ----                otparentid_from_project,
                    ----                otdataname_from_project,
                    ----                otdatastatus,
                    ----                status
                    ----            )
                    ----            SELECT TOP (@BatchSize)
                    ----                @corr_id,
                    ----                d.foreign_index_id,
                    ----                d.sourcelocation,
                    ----                d.otdataid,
                    ----                d.otsubtype,
                    ----                d.otdataname,
                    ----                d.otversion,
                    ----                CASE
                    ----                    WHEN p.folderpath IS NULL OR p.folderpath = ''
                    ----                        THEN d.otdataname
                    ----                    ELSE p.folderpath + '\' + d.otdataname
                    ----                END AS otancestor,
                    ----                d.otfilelength,
                    ----                d.otdatetimecreated,
                    ----                d.otdatetimelastupdated,
                    ----                d.parentid,
                    ----                d.sourcelocation_from_project,
                    ----                d.filelength_from_project,
                    ----                d.textlength_from_project,
                    ----                d.otparentid_from_project,
                    ----                d.otdataname_from_project,
                    ----                d.otdatastatus,
                    ----                d.status
                    ----            FROM #distinct_doc_nodes AS d
                    ----            LEFT JOIN #paths AS p
                    ----                ON p.folderid = d.parentid
                    ----            WHERE d.otdataid > @last_otdataid
                    ----            ORDER BY d.otdataid ASC;

                    ----            SET @rows_inserted = @@ROWCOUNT;

                    ----            IF @rows_inserted = 0
                    ----            BEGIN
                    ----                COMMIT TRAN;
                    ----                BREAK;
                    ----            END;

                    ----            ----------------------------------------------------------------
                    ----            -- Advance cursor safely (no gaps, no duplicates)
                    ----            ----------------------------------------------------------------
                    ----            SELECT @last_otdataid = MAX(otdataid)
                    ----            FROM
                    ----            (
                    ----                SELECT TOP (@rows_inserted) otdataid
                    ----                FROM #distinct_doc_nodes
                    ----                WHERE otdataid > @last_otdataid
                    ----                ORDER BY otdataid ASC
                    ----            ) AS batch;

                    ----            COMMIT TRAN;

                    ----            ----------------------------------------------------------------
                    ----            -- Optional throttling (uncomment if needed)
                    ----            ----------------------------------------------------------------
                    ----            -- WAITFOR DELAY '00:00:00.050';

                    ----IF @loglevel = 'info' AND @rows_inserted > 0
                    ----BEGIN
                    ----    EXEC srp.audit_insertlog
                    ----        @message = CONCAT(
                    ----            N'Recrawl batch inserted. job_id=',
                    ----            @crawlprojectjob_id,
                    ----            N', rows=',
                    ----            @rows_inserted,
                    ----            N', last_otdataid=',
                    ----            @last_otdataid
                    ----        ),
                    ----        @procname = @proc,
                    ----        @sessionscript = @sessionscript;
                    ----END;

                    ----        END;
                    ---batch insertion end--------------------------
                    

                    --below INSERT INTO works for less than <1m reocrds
                    --we are not expecting large amount of data for the recrawl scenarios, at most <10k

                    INSERT INTO [esp].[crawlprojectjob_backlog_recrawl]
                   (
                     [foreign_record_id]
                    ,[foreign_record_tablename]
                    ,[foreign_index_id]
                    ,[foreign_index_tablename]
                    ,[crawlprojectjob_id_from_project]
                    ,[crawlprojectjob_id]
                    ,[projectid]
                    ,[correlation_id]
                    ,[sourcelocation]
                    ,[otdataid]
                    ,[otsubtype]
                    ,[otdataname]
                    ,[otversion]
                    ,[otancestor]
                    ,[otfilelength]
                    ,[otdatetimecreated]
                    ,[otdatetimelastupdated]
                    ,[parentid]
                    ,[sourcelocation_from_project]
                    ,[filelength_from_project]
                    ,[textlength_from_project]
                    ,[otparentid_from_project]
                    ,[otdataname_from_project]
                    ,[otdatastatus]
                    ,[status]
                    ,[foreign_agentjob_id]
                   )
                   SELECT
                    d.[foreign_record_id],
                    d.[foreign_record_tablename],
                    d.[foreign_index_id],
                    d.[foreign_index_tablename],
                    d.[crawlprojectjob_id_from_project],
                    d.[crawlprojectjob_id],
                    d.[projectid],
                    @corr_id,
                    d.[sourcelocation],
                    d.[otdataid],
                    d.[otsubtype],
                    d.[otdataname],
                    d.[otversion],
                     CASE
                        WHEN p.folderpath IS NULL OR p.folderpath = ''
                            THEN d.otdataname
                        ELSE p.folderpath + '\' + d.otdataname
                    END AS [otancestor],
                    d.[otfilelength],
                    d.[otdatetimecreated],
                    d.[otdatetimelastupdated],
                    d.[parentid],
                   d.[sourcelocation_from_project],
                   d.[filelength_from_project],
                   d.[textlength_from_project],
                   d.[otparentid_from_project],
                   d.[otdataname_from_project],
                   d.[otdatastatus],
                   d.[status],
                   d.[foreign_agentjob_id]
                    FROM [esp].[staging_crawlprojectjob_backlog] AS d
                         LEFT JOIN [esp].[staging_crawlprojectjob_backlog_folder] AS p
                         ON 
                                p.folderid = d.parentid
                         AND    p.[crawlprojectjob_id] = d.[crawlprojectjob_id]
                         AND    p.[session_id] = d.[session_id]
                    WHERE
                            d.[session_id] =  @session_id
                        AND d.[crawlprojectjob_id] = @crawlprojectjob_id
                        AND d.[foreign_agentjob_id] =  @agentjob_id
                    --20260518 wm
                    -- only insert latest node if updated nodeid found
                     --AND (
                     --   NOT EXISTS
                     --   (
                     --       SELECT 1
                     --       FROM esp.crawlprojectjob_backlog_recrawl bl
                     --       WHERE bl.sourcelocation = d.sourcelocation
                     --         AND bl.otdataid = d.otdataid
                     --   )
                     --   OR EXISTS
                     --   (
                     --       SELECT 1
                     --       FROM esp.crawlprojectjob_backlog_recrawl bl
                     --       WHERE bl.sourcelocation = d.sourcelocation
                     --         AND bl.otdataid = d.otdataid
                     --         AND d.otdatetimelastupdated > bl.otdatetimelastupdated
                     --   )
                    --)
                     ORDER BY
                         CASE WHEN d.otfilelength IS NULL THEN 1 ELSE 0 END, -- push NULLs last
                            d.otfilelength ASC, -- smaller files first
                            d.otdataid ASC  -- deterministic order
                        OPTION (MAXDOP 1);
                    ;

                    SET @rowcount = @@ROWCOUNT;                   
                   
                    SET @logmessage =
                        N'INSERT INTO [esp].[crawlprojectjob_backlog] from [esp].[staging_crawlprojectjob_backlog]'
                        + N'crawlprojectjob_id=' + CAST(@crawlprojectjob_id AS NVARCHAR(20))
                        + N', rowcount=' + CAST(@rowcount AS NVARCHAR(20)) 
                    ;
                    EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;

                    --SELECT @last_indexid = MAX([foreign_index_id]) FROM [esp].[crawlprojectjob_backlog_recrawl] 
                    --WHERE  
                    --    [correlation_id] = @corr_id
                    --AND [crawlprojectjob_id] = @crawlprojectjob_id;

                    --UPDATE 
                    --[esp].[crawlprojectjob]
                    --SET 
                    --[foreign_index_id]= @last_indexid
                    --WHERE id = @crawlprojectjob_id;

                    -- SET @rowcount = @@ROWCOUNT;                   
                   
                    --SET @logmessage =
                    --    N'update [esp].[crawlprojectjob] with last index id.'
                    --    + N',crawlprojectjob_id=' + CAST(@crawlprojectjob_id AS NVARCHAR(20))
                    --    + N',last_indexid=' + CAST(@last_indexid AS NVARCHAR(20))
                    --    + N', rowcount=' + CAST(@rowcount AS NVARCHAR(20)) 
                    --;
                    -- EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;

                SET @returnresult = 'initialization done';
                SELECT
                    @rowcount AS returncode,
                    @returnresult AS returnresult;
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
