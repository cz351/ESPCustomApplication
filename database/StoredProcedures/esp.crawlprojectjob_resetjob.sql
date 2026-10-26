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
    Clears all crawl-related data for the specified project by:
        1. Archiving projectjob_transactiondetail
        2. Deleting projectjob_transactiondetail
        3. Archiving crawlprojectjob_transactiondetail
        4. Deleting crawlprojectjob_transactiondetail
        5. Archiving crawlprojectjob_backlog
        6. Deleting crawlprojectjob_backlog
        7. Deleting crawlprojectjob

Notes:
    - Executes in a single transaction (all‑or‑nothing)
    - Uses normalized crawlprojectjob_sourcelocation table

Required Indexes:
    CREATE INDEX IX_projectjob_transactiondetail_projectid_id
        ON esp.projectjob_transactiondetail (projectid, id);

    CREATE INDEX IX_crawlprojectjob_transactiondetail_projectid_id
        ON esp.crawlprojectjob_transactiondetail (projectid, id);

    CREATE INDEX IX_crawlprojectjob_backlog_id
        ON esp.crawlprojectjob_backlog (id);

    CREATE INDEX IX_crawlprojectjob_backlog_sourcelocation_id
        ON esp.crawlprojectjob_backlog (sourcelocation, id);
*/

CREATE PROCEDURE [esp].[crawlprojectjob_resetjob]
(
    @projectid     BIGINT,
    @returnresult  NVARCHAR(200) = NULL OUTPUT
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
     ------------------------------------------------------------
    -- Context & logging
    ------------------------------------------------------------
    DECLARE
        @spreturn INT,
        @proc          SYSNAME = OBJECT_SCHEMA_NAME(@@PROCID) + '.' + OBJECT_NAME(@@PROCID),
        @corr_id       UNIQUEIDENTIFIER =  COALESCE(CAST(SESSION_CONTEXT(N'correlationid') AS UNIQUEIDENTIFIER),NEWID()),
        @level_error INT = 1,
        @level_info  INT = 3,
        @level_trace INT = 5;

    EXEC sys.sp_set_session_context @key = N'correlationid', @value = @corr_id;
    
    ------------------------------------------------------------
    -- Variables & Messages
    ------------------------------------------------------------
    DECLARE @Message_invalidParameters NVARCHAR(200) =
        N'Invalid parameters. projectid cannot be null or <= 0.';

    DECLARE 
	    @rowcount  INT = 0,
        @currentrowcount INT = 0,
        @logmessage NVARCHAR(4000),
        @insert_delete_batchsize INT = 10000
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
    -- Begin transactional reset
    ------------------------------------------------------------
    BEGIN TRY
        --------------------------------------------------------
        -- Temp table for batch IDs
        --------------------------------------------------------
        CREATE TABLE #batch
        (
            id BIGINT NOT NULL PRIMARY KEY
        );
        --------------------------------------------------------
        -- 2. Archive & delete crawlprojectjob_transactiondetail
        --------------------------------------------------------
        WHILE 1 = 1
        BEGIN
            TRUNCATE TABLE #batch;

            INSERT INTO #batch (id)
            SELECT TOP (@insert_delete_batchsize) cjtd.id
            FROM esp.crawlprojectjob_transactiondetail AS cjtd
            WHERE cjtd.projectid = @projectid
            ORDER BY cjtd.id;

            SET @currentrowcount = @@ROWCOUNT;
 
            SET @logmessage = CONCAT (
                            N'query esp.crawlprojectjob_transactiondetail',
                            ',projectid:', CAST(@projectid AS NVARCHAR(10)),
                            ',rowcount:', @currentrowcount
                            );
             EXEC srp.audit_insertlog @loglevel = @level_info,  @procname = @proc,  @message = @logmessage;      

            IF @currentrowcount = 0
                BREAK;

            INSERT INTO esp.archived_crawlprojectjob_transactiondetail
            (
                crawlprojectjob_transactiondetail_id,
                crawlprojectjob_id,
                projectid,
                sourcelocation,
                foreign_index_id,
                otdataid,
                datetimecontentdownloaded,
                datetimemetadatadownloaded,
                datetimetextextracted,
                textlength,
                filelength,
                project_crawleditem_id,
                contentextractionstatus,
                status,
                crawlprojectjob_transactiondetail_datetimecreated,
                foreign_index_tablename,
				agentjob_id_recrawl
            )
            SELECT
                cjtd.id,
                cjtd.crawlprojectjob_id,
                cjtd.projectid,
                cjtd.sourcelocation,
                cjtd.foreign_index_id,
                cjtd.otdataid,
                cjtd.datetimecontentdownloaded,
                cjtd.datetimemetadatadownloaded,
                cjtd.datetimetextextracted,
                cjtd.textlength,
                cjtd.filelength,
                cjtd.project_crawleditem_id,
                cjtd.contentextractionstatus,
                cjtd.status,
                cjtd.datetimecreated,
                cjtd.foreign_index_tablename,
				cjtd.agentjob_id_recrawl
            FROM esp.crawlprojectjob_transactiondetail AS cjtd
            JOIN #batch b ON b.id = cjtd.id;

            SET @currentrowcount = @@ROWCOUNT;
            SET @rowcount += @currentrowcount;

            SET @logmessage = CONCAT (
                            N'query esp.archived_crawlprojectjob_transactiondetail',
                            ',projectid:', CAST(@projectid AS NVARCHAR(10)),
                            ',rowcount:', @rowcount
                            );
             EXEC srp.audit_insertlog @loglevel = @level_info,  @procname = @proc,  @message = @logmessage;                     

            DELETE cjtd
            FROM esp.crawlprojectjob_transactiondetail AS cjtd
            JOIN #batch b ON b.id = cjtd.id;
        END;

        --------------------------------------------------------
        -- 3. Archive & delete crawlprojectjob_backlog
        --    Only sourcelocations NOT used by other active projects
        --------------------------------------------------------
        CREATE TABLE #unusedsourcelocationbyotherproject
        (
            sourcelocation BIGINT NOT NULL PRIMARY KEY
        );

        INSERT INTO #unusedsourcelocationbyotherproject (sourcelocation)
        SELECT DISTINCT sl.sourcelocation
        FROM esp.crawlprojectjob_sourcelocation AS sl
        WHERE sl.projectid = @projectid
          AND NOT EXISTS
          (
              SELECT 1
              FROM esp.crawlprojectjob_sourcelocation sl_active
              JOIN esp.crawlprojectjob cj_active
                  ON cj_active.projectid = sl_active.projectid
              WHERE sl_active.sourcelocation = sl.sourcelocation
                AND cj_active.status = 'activated'
                AND cj_active.projectid <> @projectid
          );

           SET @currentrowcount = @@ROWCOUNT;

            SET @logmessage = CONCAT (
                            N'INSERT INTO #unusedsourcelocationbyotherproject (sourcelocation)',
                            ',projectid:', CAST(@projectid AS NVARCHAR(10)),
                            ',rowcount:', @currentrowcount
                            );
             EXEC srp.audit_insertlog @loglevel = @level_info,  @procname = @proc,  @message = @logmessage; 


        IF EXISTS (SELECT 1 FROM #unusedsourcelocationbyotherproject)
        BEGIN
            WHILE 1 = 1
            BEGIN
                TRUNCATE TABLE #batch;

                INSERT INTO #batch (id)
                SELECT TOP (@insert_delete_batchsize) b.id
                FROM esp.crawlprojectjob_backlog AS b
                JOIN #unusedsourcelocationbyotherproject u
                    ON u.sourcelocation = b.sourcelocation
                ORDER BY b.id;

                 SET @currentrowcount = @@ROWCOUNT;
           
                SET @logmessage = CONCAT (
                            N'IF EXISTS #unusedsourcelocationbyotherproject.',
                            ',projectid:', CAST(@projectid AS NVARCHAR(10)),
                            ',rowcount:', @currentrowcount
                            );
                EXEC srp.audit_insertlog @loglevel = @level_info,  @procname = @proc,  @message = @logmessage; 
               
                IF @currentrowcount = 0
                    BREAK;

                INSERT INTO esp.archived_crawlprojectjob_backlog
                (
                    sourcelocation,
                    otdataid,
                    otsubtype,
                    otdataname,
                    otversion,
                    otancestor,
                    otfilelength,
                    otdatetimecreated,
                    crawlprojectjob_backlog_datetimecreated,
                    parentid,
                    crawlprojectjob_backlog_id,
                    nature
                )
                SELECT
                    b.sourcelocation,
                    b.otdataid,
                    b.otsubtype,
                    b.otdataname,
                    b.otversion,
                    b.otancestor,
                    b.otfilelength,
                    b.otdatetimecreated,
                    b.datetimecreated,
                    b.parentid,
                    b.id,
                    nature
                FROM esp.crawlprojectjob_backlog AS b
                JOIN #batch t ON t.id = b.id;

                SET @currentrowcount = @@ROWCOUNT;
                SET @rowcount += @currentrowcount;

                SET @logmessage = CONCAT (
                            N'INSERT INTO esp.archived_crawlprojectjob_backlog',
                            ',projectid:', CAST(@projectid AS NVARCHAR(10)),
                            ',rowcount:', @currentrowcount
                            );
                EXEC srp.audit_insertlog @loglevel = @level_info,  @procname = @proc,  @message = @logmessage; 

                DELETE b
                FROM esp.crawlprojectjob_backlog AS b
                JOIN #batch t ON t.id = b.id;
            END;
        END;

        --------------------------------------------------------
        -- 4. Archive & delete crawlprojectjob
        --------------------------------------------------------
        INSERT INTO esp.archived_crawlprojectjob
        (
            projectid,
            runningmode,
            foreign_index_id,
            nature,
            jobscript,
            datajobname,
            status,
            seqindex,
            runninginterval,
            resetbacklogfromsourcelocation,
            crawlprojectjob_id,
            crawlprojectjob_datetimecreated,
            foreign_index_id_lastzerorowreturn,
            runningstatus
        )
        SELECT
            projectid,
            runningmode,
            foreign_index_id,
            nature,
            jobscript,
            datajobname,
            status,
            seqindex,
            runninginterval,
            resetbacklogfromsourcelocation,
            id,
            datetimecreated,
            foreign_index_id_lastzerorowreturn,
            runningstatus
        FROM esp.crawlprojectjob
        WHERE projectid = @projectid;

         SET @currentrowcount = @@ROWCOUNT;
         SET @logmessage = CONCAT (
                            N'INSERT INTO esp.archived_crawlprojectjob.',
                            ',projectid:', CAST(@projectid AS NVARCHAR(10)),
                            ',rowcount:', @currentrowcount
                            );
        EXEC srp.audit_insertlog @loglevel = @level_info,  @procname = @proc,  @message = @logmessage; 


        --clear the actived job for the project
        UPDATE [srp].[agentjob] 
        SET
        [status] = 'cancelled',
        [datetimelastupdated] = GETDATE(),
        [scriptreturnresult] = 'cancelled due to project reset.'
        WHERE
        [status] = 'activated' 
        AND [foreign_table] = 'esp.crawlprojectjob' 
        AND [foreign_id] in
        (
          SELECT
            id
            FROM esp.crawlprojectjob
          WHERE projectid = @projectid
        );

        DELETE FROM esp.crawlprojectjob
        WHERE projectid = @projectid;

        DELETE FROM esp.crawlprojectjob_sourcelocation
        WHERE projectid = @projectid;

        DELETE FROM esp.crawlproject
        WHERE projectid = @projectid;

    

        --UPDATE esp.crawlproject
        --SET 
        --[status] = 'reset',
        --[datetimelastupdated] = sysdatetime()
        --WHERE projectid = @projectid;

        --------------------------------------------------------
        -- Cleanup & commit
        --------------------------------------------------------
        DROP TABLE IF EXISTS #batch;
        DROP TABLE IF EXISTS #unusedsourcelocationbyotherproject;

        --COMMIT TRAN exec_deletion;

        SET @returnresult = N'Project reset completed successfully.';

        SELECT
            @rowcount     AS returncode,
            @returnresult AS returnresult;

        RETURN @rowcount;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRAN exec_deletion;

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
