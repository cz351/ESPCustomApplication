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
CREATE PROCEDURE [esp].[crawlprojectjob_preparebacklog_recrawl_crawl_failed_data]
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
        N'Invalid parameters. crawlprojectjob_id cannot be null or <= 0.';

    --------------------------------------------------------------------
    -- Working variables
    --------------------------------------------------------------------
    DECLARE
        @spreturn     INT,
        @rowcount INT = 0,
        @updatedrowcount INT = 0,
        @logmessage NVARCHAR(4000),
        @projectid BIGINT
        ;

    --------------------------------------------------------------------
    -- Resolve crawl project context
    --------------------------------------------------------------------
    SELECT
        @projectid = projectid
    FROM esp.crawlprojectjob
    WHERE id = @crawlprojectjob_id;

    IF @projectid IS NULL
    BEGIN
        SET @returnresult = N'@projectid not found.';
        RETURN -1;
    END;

      DECLARE @inserted_transactiondetail TABLE
    (
        transactiondetail_id BIGINT NOT NULL PRIMARY KEY
    );

    --------------------------------------------------------------------
    -- Main processing
    --------------------------------------------------------------------
    BEGIN TRY  
        -- PARTITION BY otdataid
        -- rn will be (1,2,3...)
        --intend to filter out duplication of otdataid
        ;WITH cte_from_crawlprojectjob_transactiondetail AS
        (
            SELECT
                id AS foreign_record_id,
                'esp.crawlprojectjob_transactiondetail' AS foreign_record_tablename,
                foreign_index_id,
                foreign_index_tablename,
                crawlprojectjob_id  AS crawlprojectjob_id_from_project,
                @crawlprojectjob_id AS crawlprojectjob_id,
                @projectid AS projectid,

                sourcelocation,
                otdataid,
                filelength,
                textlength,
                JSON_VALUE(properties, '$.OT_NAME')       AS otdataname_from_project,
                JSON_VALUE(properties, '$.OT_ParentId')   AS otparentid_from_project,
                status,
                ROW_NUMBER() OVER
                (
                    PARTITION BY otdataid
                    ORDER BY id DESC   -- choose the latest (or change logic)
                ) AS rn
            FROM [esp].[crawlprojectjob_transactiondetail]
            WHERE
                projectid = @projectid
                AND agentjob_id_recrawl is null 
                AND status IN 
                (
                    SELECT [status]
                    FROM [srp].[statuslist]
                    WHERE [nature] = 'crawl_failed'
                )
            OR
            ---temp start
            ---ON W.M. 28/09/2026
            contentextractionstatus like '%E2EEDecryptionFailed%'
            --temp end 
        )
        -- no duplicated otdataid will be inserted
         INSERT INTO [esp].[staging_crawlprojectjob_backlog] 
        (   
            [session_id],
            crawlprojectjob_id,
            projectid,
            otdataid,
            sourcelocation,

            foreign_record_id,
            foreign_record_tablename,
            foreign_index_id,
            foreign_index_tablename,
            crawlprojectjob_id_from_project,

            sourcelocation_from_project,
            filelength_from_project,
            textlength_from_project,
            otdataname_from_project,
            otparentid_from_project,
            status,
            foreign_agentjob_id
        )
        OUTPUT inserted.foreign_record_id
        INTO @inserted_transactiondetail (transactiondetail_id)
        SELECT
            @session_id,
            crawlprojectjob_id,
            projectid,
            otdataid,
            sourcelocation,

            foreign_record_id,
            foreign_record_tablename,
            foreign_index_id,
            foreign_index_tablename,
            crawlprojectjob_id_from_project,
            sourcelocation,
            filelength,
            textlength,
            otdataname_from_project,
            otparentid_from_project,
            status,
            @agentjob_id
        FROM
            cte_from_crawlprojectjob_transactiondetail cte
        WHERE
            cte.rn = 1 
        AND NOT EXISTS
        (
            SELECT 1
            FROM [esp].[staging_crawlprojectjob_backlog] s
            WHERE s.otdataid = cte.otdataid
              AND s.crawlprojectjob_id = @crawlprojectjob_id
              AND s.session_id = @session_id
              AND s.projectid = @projectid
        )

         SET @rowcount =  @@ROWCOUNT;

         IF @rowcount > 0 AND @agentjob_id IS NOT NULL
        BEGIN
            UPDATE td
            SET 
                agentjob_id_recrawl = @agentjob_id
            FROM 
                [esp].[crawlprojectjob_transactiondetail] td
            INNER JOIN 
                @inserted_transactiondetail inserted_td
            ON 
                inserted_td.transactiondetail_id = td.id;

            SET @updatedrowcount = @@ROWCOUNT;
        END


            SET @logmessage =
                N'prepare data into [esp].[staging_crawlprojectjob_backlog] . '
                + N'crawlprojectjob_id=' + CAST(@crawlprojectjob_id AS NVARCHAR(20))
                + N',agentjob_id=' + ISNULL(CAST(@agentjob_id AS NVARCHAR(20)), N'NULL')
                + N',projectid=' +  CAST(@projectid AS NVARCHAR(20))
                + N',rowcount=' +  CAST(@rowcount AS NVARCHAR(20))
                + N',updatedrowcount=' +  CAST(@updatedrowcount AS NVARCHAR(20))
                + N', returncode=' + CAST(@spreturn AS NVARCHAR(20))
                + N', returnresult=' + @returnresult
                ;
          EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;
       
            SET @returnresult = 'data inserted to staging done'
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
