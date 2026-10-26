USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
/***********************************************************************
Parameters:

Who calls this:
    otcrawler.exe
Purpose:

Scenarios:

Notes:
weekly Reorganize 
ALTER INDEX [IX_crawlprojectjob_id_foreign_index_id] ON [esp].[crawlprojectjob_transactiondetail] REORGANIZE  WITH ( LOB_COMPACTION = ON )
ALTER INDEX [IX_crawlprojectjobtransactiondetail_otdataid] ON [esp].[crawlprojectjob_transactiondetail] REORGANIZE  WITH ( LOB_COMPACTION = ON )

Rebuild only if fragmentation > 30%
ALTER INDEX [IX_crawlprojectjob_id_foreign_index_id] ON [esp].[crawlprojectjob_transactiondetail] REBUILD PARTITION = ALL WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON)
ALTER INDEX [IX_crawlprojectjobtransactiondetail_otdataid] ON [esp].[crawlprojectjob_transactiondetail] REBUILD PARTITION = ALL WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON)

***********************************************************************/
CREATE PROCEDURE [esp].[crawlprojectJobtransactiondetail_upsert]
    @id BIGINT = NULL,
    @crawlprojectjob_id BIGINT,
    @projectid BIGINT,
    @sourcelocation NVARCHAR(500),
    @foreign_index_id BIGINT = NULL,
    @datetimecreated DATETIME2 = NULL,
    @datetimecontentdownloaded DATETIME = NULL,
    @datetimemetadatadownloaded DATETIME = NULL,
    @datetimetextextracted DATETIME = NULL,
    @textlength BIGINT = NULL,
    @filelength BIGINT = NULL,
    @contentextractionstatus NVARCHAR(200) = NULL, --E2EEDecryptionFailed, E2EEHeaderFailed, MetadataExtractionFailed, ContentExtracted, MetadataExtracted
    @status NVARCHAR(100) = NULL, --For D1(Submitted, Pending, Failed_DocumentContentCached_Exceeded, Failed_Unknown, Failed_Others
    @project_crawleditem_id BIGINT = NULL,
    @otdataid BIGINT = NULL,
    @otdatetimelastupdated DATETIME2 = NULL,
    @properties NVARCHAR(MAX) = NULL,
    @out_id BIGINT OUTPUT,
    @returnresult NVARCHAR(200) = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE
        @proc          SYSNAME = OBJECT_SCHEMA_NAME(@@PROCID) + '.' + OBJECT_NAME(@@PROCID),
        @corr_id       UNIQUEIDENTIFIER =  NEWID(),
        @level_error INT = 1,
        @level_info  INT = 3,
        @level_trace INT = 5;

    EXEC sys.sp_set_session_context @key = N'correlationid', @value = @corr_id;    
    
    DECLARE 
	    @rowcount  INT = 0,
        @logmessage NVARCHAR(4000),
        @spreturn INT
        ;  
    
    DECLARE 
          @crawl_nature NVARCHAR(50)
        , @crawl_nature_index_full NVARCHAR(50) = N'index_full'
        , @crawl_nature_index_incremental_api NVARCHAR(50) = N'index_incremental_api'
        , @crawl_nature_index_recrawl_crawlfailed NVARCHAR(50) = N'index_recrawl_crawlfailed'
        , @crawl_nature_index_recrawl_d1failed NVARCHAR(50) = N'index_recrawl_d1failed'
        ;
 
    DECLARE
         @crawl_sourcetable NVARCHAR(50)
        ,@crawl_sourcetable_index_full NVARCHAR(50) = N'esp.crawlprojectjob_backlog'
        ,@crawl_sourcetable_index_recrawl NVARCHAR(50) = N'esp.crawlprojectjob_backlog_recrawl'
        ,@crawl_sourcetable_incremental_api NVARCHAR(50) = N'SRPCustomApplication.esp.CurrentChanges'
        ;

    DECLARE 
          @backlog_id BIGINT,
          @backlog_status_crawled NVARCHAR(50) = N'crawled',
          @matched_blacklist_status NVARCHAR(50)
        ;

    --------------------------------------------------------------------
    -- Messages
    --------------------------------------------------------------------
    DECLARE @Message_invalidParamters NVARCHAR(200) =
        N'Invalid parameters. @otdataid cannot be null.';  



    IF @otdataid IS NULL OR @crawlprojectjob_id IS NULL OR @projectid IS NULL
        BEGIN
            SET @returnresult = @Message_invalidParamters;
            RETURN -1;
    END;

    SELECT 
        @crawl_nature = nature 
    FROM esp.crawlprojectjob
    WHERE
        id = @crawlprojectjob_id

    
     SET @crawl_sourcetable =
        CASE
            WHEN @crawl_nature = @crawl_nature_index_full  THEN @crawl_sourcetable_index_full
            WHEN @crawl_nature = @crawl_nature_index_recrawl_crawlfailed THEN @crawl_sourcetable_index_recrawl
            WHEN @crawl_nature = @crawl_nature_index_recrawl_d1failed THEN @crawl_sourcetable_index_recrawl
            WHEN @crawl_nature = @crawl_nature_index_incremental_api THEN @crawl_sourcetable_incremental_api
            ELSE NULL
        END;

    BEGIN TRY
        BEGIN TRANSACTION;

         SET @logmessage = CONCAT (
                            N'[esp].[crawlprojectJobtransactiondetail_upsert] called',
                            ',crawlprojectjob_id:', CAST(@crawlprojectjob_id AS NVARCHAR(10)),
                            ',crawl_nature:', CAST(@crawl_nature AS NVARCHAR(50)),
                            ',crawl_sourcetable:', CAST(@crawl_sourcetable AS NVARCHAR(50)),
                            ',projectid:', CAST(@projectid AS NVARCHAR(10)),
                            ',otdataid:', CAST(@otdataid AS NVARCHAR(10))
                            );
        EXEC srp.audit_insertlog @loglevel = @level_info,  @procname = @proc,  @message = @logmessage;

        -- Try update first (if @id supplied)
 ------------------- there will be no update scenarios currently -----------------code will ignore below------------------------------
        IF @id IS NOT NULL
        BEGIN
            UPDATE esp.crawlprojectjob_transactiondetail WITH (UPDLOCK, SERIALIZABLE)
            SET
                crawlprojectjob_id = @crawlprojectjob_id,
                projectid = @projectid,
                sourcelocation = @sourcelocation,
                foreign_index_id = @foreign_index_id,
                datetimecreated = @datetimecreated,
                datetimecontentdownloaded = @datetimecontentdownloaded,
                datetimemetadatadownloaded = @datetimemetadatadownloaded,
                datetimetextextracted = @datetimetextextracted,
                textlength = @textlength,
                filelength = @filelength,
                project_crawleditem_id = @project_crawleditem_id,
                otdataid = @otdataid,
                contentextractionstatus = @contentextractionstatus,
                status = @status,
                otdatetimelastupdated = @otdatetimelastupdated,
                properties = @properties
            WHERE id = @id;

            IF @@ROWCOUNT > 0
            BEGIN
                SET @out_id = @id;
                COMMIT TRANSACTION;
                RETURN 0;
            END
        END
        -----------------code will ignore aboved------------------------------

        -- Insert path: capture inserted id reliably using OUTPUT
        DECLARE @NewIds TABLE (id BIGINT, backlog_id BIGINT);

        INSERT INTO esp.crawlprojectjob_transactiondetail
        (
            crawlprojectjob_id,
            projectid,
            sourcelocation,
            foreign_index_id,
            datetimecreated,
            datetimecontentdownloaded,
            datetimemetadatadownloaded,
            datetimetextextracted,
            textlength,
            filelength,
            project_crawleditem_id,
            otdataid,
            contentextractionstatus,
            status,
            otdatetimelastupdated,
            properties,
            foreign_index_tablename
        )
        OUTPUT 
                inserted.id,
                inserted.foreign_index_id
        INTO @NewIds(id,backlog_id)
        VALUES
        (
            @crawlprojectjob_id,
            @projectid,
            @sourcelocation,
            @foreign_index_id,
            @datetimecreated,
            @datetimecontentdownloaded,
            @datetimemetadatadownloaded,
            @datetimetextextracted,
            @textlength,
            @filelength,
            @project_crawleditem_id,
            @otdataid,
            @contentextractionstatus,
            @status,
            @otdatetimelastupdated,
            @properties,
            @crawl_sourcetable
        );
        SET @rowcount = @@ROWCOUNT;

            SELECT TOP (1) 
                @out_id = id, 
                @backlog_id = backlog_id 
            FROM @NewIds 
            ;
        
            --SET @id = @out_id;
             SET @logmessage = CONCAT (
                                N'INSERT INTO esp.crawlprojectjob_transactiondetail done',
                                ',crawlprojectjob_id:', CAST(@crawlprojectjob_id AS NVARCHAR(10)),
                                ',crawl_nature:', CAST(@crawl_nature AS NVARCHAR(50)),
                                ',crawl_sourcetable:', CAST(@crawl_sourcetable AS NVARCHAR(50)),
                                ',projectid:', CAST(@projectid AS NVARCHAR(10)),
                                ',otdataid:', CAST(@otdataid AS NVARCHAR(10)),
                                ',out_id:', CAST(@out_id AS NVARCHAR(10)),
                                ',rowcount:', CAST(@rowcount AS NVARCHAR(10))
                                );

            EXEC srp.audit_insertlog @loglevel = @level_info,  @procname = @proc,  @message = @logmessage;

            IF @backlog_id IS NOT NULL AND @backlog_id > 0 BEGIN
              --this node id not from api_incremental 

               IF @crawl_sourcetable = @crawl_sourcetable_index_full BEGIN
               --full crawl (include full_index, sql_incremental,sql_index_missing)
                    UPDATE esp.crawlprojectjob_backlog 
                    SET 
                        backlog_status = @backlog_status_crawled
                    WHERE
                        id = @backlog_id
               END

               ELSE IF @crawl_sourcetable = @crawl_sourcetable_index_recrawl BEGIN
               --recrawl (include crawl_failed, d1_failed)
                    UPDATE esp.crawlprojectjob_backlog_recrawl 
                    SET 
                        backlog_status = @backlog_status_crawled
                    WHERE
                        id = @backlog_id
               END

                SET @logmessage = CONCAT (
                    N'UPDATE backlog table done',
                    N',crawl_nature:', CAST(@crawl_nature AS NVARCHAR(50)),
                    N',crawl_sourcetable:', CAST(@crawl_sourcetable AS NVARCHAR(50)),
                    N',otdataid:', CAST(@otdataid AS NVARCHAR(10)),
                    N',backlog_id:', CAST(@backlog_id AS NVARCHAR(10))
                    );
                EXEC srp.audit_insertlog @loglevel = @level_info,  @procname = @proc,  @message = @logmessage;
             END 



        --blacklisted_nodes
        --node get blackedlisted during,
        --  1.[esp].[crawlprojectJobtransactiondetail_upsert] - after content extrated by otcrawler.exe
        --node get removed from blackedlisted,
        --  1.[esp].[crawlprojectJobtransactiondetail_upsert] - after content extrated by otcrawler.exe (incremental crawl)
        --  2.[opentext].[crawlprojectjob_initilization_populatebacklog] - during index reqest from opentext (full crawl)
        --  temp comment out for time being, as blackedlisted function shall covered by aboved notes 

    --removed from balckedlist table 
        DELETE bn
        FROM [esp].[blacklisted_nodes] AS bn
        WHERE bn.otdataid = @otdataid
          AND @otdatetimelastupdated IS NOT NULL
          AND bn.otdatetimelastupdated IS NOT NULL
          AND @otdatetimelastupdated > bn.otdatetimelastupdated;
      
         SET @rowcount = @@ROWCOUNT;

          SET @logmessage = CONCAT (
                            N'DELETE [esp].[blacklisted_nodes] done',
                            ',crawlprojectjob_id:', CAST(@crawlprojectjob_id AS NVARCHAR(10)),
                            ',projectid:', CAST(@projectid AS NVARCHAR(10)),
                            ',otdataid:', CAST(@otdataid AS NVARCHAR(10)),
                            ',out_id:', CAST(@out_id AS NVARCHAR(10)),
                            ',rowcount:', CAST(@rowcount AS NVARCHAR(10))
                            );

        EXEC srp.audit_insertlog @loglevel = @level_info,  @procname = @proc,  @message = @logmessage;

        --blacklisted_nodes
        --node get blackedlisted during,
        --  1.[esp].[crawlprojectJobtransactiondetail_upsert] - after content extrated by otcrawler.exe
        --node get removed from blackedlisted,
        --  1.[esp].[crawlprojectJobtransactiondetail_upsert] - after content extrated by otcrawler.exe (incremental crawl)
        --  2.[opentext].[crawlprojectjob_initilization_populatebacklog] - during index reqest from opentext (full crawl)
        --  temp comment out for time being, as blackedlisted function shall covered by aboved notes 

    -- Catch blacklisted node
    --------------------------------------------------------------------
    -- Identify the exact blacklist status or statuses
    --------------------------------------------------------------------
    SELECT
        @matched_blacklist_status =
            STRING_AGG(CONVERT(NVARCHAR(100), matched.status), N'|')
            WITHIN GROUP (ORDER BY matched.status)
    FROM
    (
        SELECT DISTINCT
            s.status
        FROM srp.statuslist AS s
        INNER JOIN STRING_SPLIT(
            ISNULL(@contentextractionstatus, N''),
            N'|'
        ) AS sp
            ON LOWER(s.status) =
               LOWER(LTRIM(RTRIM(sp.value)))
        WHERE s.nature = N'blacklist'
    ) AS matched;


    IF @matched_blacklist_status IS NOT NULL
        BEGIN
            INSERT INTO [esp].[blacklisted_nodes]
           (
            [sourcelocation]
           ,[otdataid]
           ,[otsubtype]
           ,[otdataname]
           ,[otversion]
           ,[otancestor]
           ,[otfilelength]
           ,[ottextlength]
           ,[otdatetimecreated]
           ,[otdatetimelastupdated]
           ,[parentid]
           ,[projectid]
           ,[crawlprojectjob_id]
           ,[blackedlisted_status]
           )
           values
           (
           @sourcelocation,
           @otdataid, -- required
           NULL,
           NULL,
           NULL,
           NULL,
           @filelength,
           @textlength,
           NULL,
           @otdatetimelastupdated, --required
           NULL,
           @projectid,
           @crawlprojectjob_id,
           @matched_blacklist_status
           );
           SET @rowcount = @@ROWCOUNT;

            SET @logmessage = CONCAT (
                            N'INSERT INTO [esp].[blacklisted_nodes] done',
                            ',crawlprojectjob_id:', CAST(@crawlprojectjob_id AS NVARCHAR(10)),
                            ',projectid:', CAST(@projectid AS NVARCHAR(10)),
                            ',otdataid:', CAST(@otdataid AS NVARCHAR(10)),
                            ',out_id:', CAST(@out_id AS NVARCHAR(10)),
                            ',matched_blacklist_status:', CAST(@matched_blacklist_status AS NVARCHAR(10)),
                            ',rowcount:', CAST(@rowcount AS NVARCHAR(10))
                            );

        EXEC srp.audit_insertlog @loglevel = @level_info,  @procname = @proc,  @message = @logmessage;
        END;
    COMMIT TRANSACTION;
	RETURN @rowcount;
    END TRY

    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK TRAN;   
         DECLARE @errormessage NVARCHAR(4000) = ERROR_MESSAGE();
              SET @errormessage = CONCAT(
            'error_message: ', @errormessage,
            ' | error_number=', CAST(ERROR_NUMBER() AS NVARCHAR(10)),
            ' | error_line=',   CAST(ERROR_LINE()   AS NVARCHAR(10)),
            ' | error_proc=',   ISNULL(ERROR_PROCEDURE(), @proc)
        );
        EXEC @spreturn = srp.audit_insertlog @loglevel = @level_error, @procname = @proc, @message = @errormessage;       
        RETURN @spreturn * -1;
    END CATCH
END;

GO
