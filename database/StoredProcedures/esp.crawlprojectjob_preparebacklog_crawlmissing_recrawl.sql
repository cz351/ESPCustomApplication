USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

/*
Parameters:

Caller:

Purpose:

Scenarios:

Indexes required:
*/

CREATE PROCEDURE [esp].[crawlprojectjob_preparebacklog_crawlmissing_recrawl]
(
    @crawlprojectjob_id BIGINT,
    @agentjob_id BIGINT,
    @returnresult     NVARCHAR(200) = NULL OUTPUT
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
        @level_error INT = 1,
        @level_info  INT = 3,
        @level_trace INT = 5;

    EXEC sys.sp_set_session_context @key = N'correlationid', @value = @corr_id;

        DECLARE @Message_notrequired NVARCHAR(50) =
        N'crawlprojectjob is still running or not activated or not exist';

        DECLARE @Message_return NVARCHAR(200) =
        N'query done';

       DECLARE 
         @crawlprojectnature  NVARCHAR(50) = 'index_recrawl_crawlfailed',
         @runningstatus_finished  NVARCHAR(50) = 'index_finished',
         @backlognature_crawlmissing  NVARCHAR(50) = 'crawlmissing',
         @backlog_status_recycled  NVARCHAR(50) = 'recycled',
         @sourcefrom_table_crawlprojectjob_backlog  NVARCHAR(50) = 'esp.crawlprojectjob_backlog_recrawl'
        ;

       DECLARE 
        @no_of_rows INT = 10000,
        @threshold_in_hrs_crawlended INT = 24
        ;

    DECLARE 
        @id_crawler BIGINT,
        @projectid BIGINT,
        @datetimecreated_lastrecord datetime,
        @runningstatus_indexfull NVARCHAR(50),
	    @rowcount  INT = 0,
        @updatedrowcount INT = 0,
        @logmessage NVARCHAR(4000),
        @spreturn INT;

    ------------------------------------------------------------
    -- Validate job status
    ------------------------------------------------------------
        SELECT 
            @id_crawler = id,
            @projectid = projectid
        FROM esp.crawlprojectjob AS  indexproject
        WHERE 
            projectid =
                (
                SELECT projectid from esp.crawlprojectjob WHERE id =  @crawlprojectjob_id
                )
        AND nature = @crawlprojectnature
        AND runningstatus = @runningstatus_finished  
        AND status = 'activated'

     --index still running and not yet reach to the end 'index_finished'
     --or the job not yet been activated

    IF @id_crawler IS NULL 
    BEGIN
        set @returnresult = @Message_notrequired;
        SET @logmessage =
                  N'returnresult=' + @Message_notrequired             
                + N'crawlprojectjob_id=' + CAST(@crawlprojectjob_id AS NVARCHAR(20))
                + N'id_fullcrawl=' + CAST(@id_crawler AS NVARCHAR(20))
                ;
                EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;

        RETURN 0;
    END;

    --get the last record of the full crawl committed to the  esp.crawlprojectjob_transactiondetail table
    SELECT top 1 
        @datetimecreated_lastrecord = datetimecreated
    FROM esp.crawlprojectjob_transactiondetail 
    WHERE crawlprojectjob_id = @id_crawler
    order by id desc

    --to qualify the full crawl job has already finished crawling - 24 hours idled
    IF @datetimecreated_lastrecord IS NULL OR DATEDIFF(HOUR,@datetimecreated_lastrecord, sysdatetime()) <  @threshold_in_hrs_crawlended
    BEGIN
        set @returnresult = @Message_notrequired;
          SET @logmessage =
                  N'returnresult=' + @Message_notrequired             
                + N'crawlprojectjob_id=' + CAST(@crawlprojectjob_id AS NVARCHAR(20))
                + N'agentjob_id=' + CAST(@agentjob_id AS NVARCHAR(20))
                + N'id_fullcrawl=' + CAST(@id_crawler AS NVARCHAR(20))
                + N'@datetimecreated_lastrecord=' + CAST(@datetimecreated_lastrecord AS NVARCHAR(20))
                ;
                EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;
        RETURN 0;
    END;

      DECLARE @inserted_recycled_id TABLE
    (
        crawlprojectjob_backlog_id BIGINT NOT NULL PRIMARY KEY
    );
    ------------------------------------------------------------
    -- Main logic
    ------------------------------------------------------------
    BEGIN TRY
         ------------------------------------------------------------
        -- Insert missing records (NULL or crawling) back into backlog
        --backlog_status 
        --NULL - first created
        --crawling - [crawlprojectjob_querybacklog_impt] - been selected for crawling by query [it not guaranteed been crawlled]
        --crawled  - [crawlprojectJobtransactiondetail_upsert] - updated during [crawlprojectjob_transactiondetail] inserted 
        --         - it guaranteed the row been touch and node been crawled
        ------------------------------------------------------------
        INSERT INTO esp.crawlprojectjob_backlog_recrawl
        (
            [sourcelocation]
           ,[otdataid]
           ,[otsubtype]
           ,[otdataname]
           ,[otversion]
           ,[otancestor]
           ,[otfilelength]
           ,[otdatetimecreated]
           ,[otdatetimelastupdated]
           --,[datetimecreated]
           ,[parentid]
           ,[sourcelocation_from_project]
           ,[filelength_from_project]
           ,[textlength_from_project]
           ,[otparentid_from_project]
           ,[otdataname_from_project]
           ,[otdatastatus]
           ,[status]
           ,[foreign_index_id]
           ,[correlation_id]
           ,[crawlprojectjob_id_from_project]
           ,[crawlprojectjob_id]
           ,[foreign_index_tablename]
           ,[foreign_record_id]
           ,[foreign_record_tablename]
           ,[projectid]
           ,[foreign_agentjob_id]
           --,[correlation_id_selectbatch]
           --,[datetime_selectbatch]
           --,[id_selectbatch]
           --,[backlog_status]
           ,[nature]
        )
        OUTPUT inserted.foreign_record_id
        INTO @inserted_recycled_id (crawlprojectjob_backlog_id)
        SELECT
             bl.[sourcelocation]
           , bl.[otdataid]
           , bl.[otsubtype]
           , bl.[otdataname]
           , bl.[otversion]
           , bl.[otancestor]
           , bl.[otfilelength]
           --, bl.[otdatetimecreated]
           , bl.[otdatetimelastupdated]
           , bl.[datetimecreated]
           , bl.[parentid]
           , bl.[sourcelocation_from_project]
           , bl.[filelength_from_project]
           , bl.[textlength_from_project]
           , bl.[otparentid_from_project]
           , bl.[otdataname_from_project]
           , bl.[otdatastatus]
           , bl.[status]
           , bl.[foreign_index_id]
           , @corr_id --,[correlation_id]
           , bl.[crawlprojectjob_id_from_project]
           , @crawlprojectjob_id --,[crawlprojectjob_id]
           ,bl.[foreign_index_tablename]
           ,bl.id --,[foreign_record_id]
           ,@sourcefrom_table_crawlprojectjob_backlog --,[foreign_record_tablename]
           ,bl.[projectid]
           ,@agentjob_id --,[foreign_agentjob_id]
           --,[correlation_id_selectbatch]
           --,[datetime_selectbatch]
           --,[id_selectbatch]
           --,[backlog_status]
           ,@backlognature_crawlmissing --,[nature]
        FROM esp.crawlprojectjob_backlog_recrawl bl
        WHERE
            bl.projectid = @projectid
        AND
            (
              --first created, not been pick up once
              bl.backlog_status IS NULL
           or 
           (
            -- been pickup before, but not been crawled since last @threshold_in_hrs_crawlended hours 
                bl.backlog_status = 'crawling'
            --AND bl.datetime_selectbatch < DATEADD(HOUR,@threshold_in_hrs_crawlended * -1,SYSDATETIME())
           )
        )
        SET @rowcount = @@ROWCOUNT;
        SET @returnresult =
                CASE 
                    WHEN @rowcount > 0 THEN 'data inserted'
                    WHEN @rowcount = 0 THEN 'No record inserted'
                    ELSE 'step failed.'
                END;

        IF @rowcount > 0 
        BEGIN
            UPDATE backlog_tb
            SET 
                backlog_status = @backlog_status_recycled
            FROM 
                [esp].[crawlprojectjob_backlog_recrawl] backlog_tb
            INNER JOIN 
                @inserted_recycled_id inserted_td
            ON 
                inserted_td.crawlprojectjob_backlog_id = backlog_tb.id;

            SET @updatedrowcount = @@ROWCOUNT;
        END

        SET @logmessage =
        N'INSERT INTO [esp].[crawlprojectjob_backlog_recrawl]. '
        + N'crawlprojectjob_id=' + CAST(@crawlprojectjob_id AS NVARCHAR(20))
        + N'agentjob_id=' + CAST(@agentjob_id AS NVARCHAR(20))
        + N'id_fullcrawl=' + CAST(@id_crawler AS NVARCHAR(20))
        + N'datetimecreated_lastrecord=' + CAST(@datetimecreated_lastrecord AS NVARCHAR(20))
        + N'updatedrowcount=' + CAST(@updatedrowcount AS NVARCHAR(20))
        + N', rowcount=' + CAST(@rowcount AS NVARCHAR(20)) 
        ;
        EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;

         return @rowcount;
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
