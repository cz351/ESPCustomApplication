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
CREATE PROCEDURE [esp].[crawlprojectjob_preparebacklog_recrawl_d1_failed_data]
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
	    @rowcount  INT = 0,
         @updatedrowcount  INT = 0,
        @projectid BIGINT,
        @logmessage NVARCHAR(4000),
        @spreturn INT,
        @last_indexid INT = 0
        ;

    --------------------------------------------------------------------
    -- Resolve crawl project context
    --------------------------------------------------------------------
    SELECT
        @projectid = projectid,
        @last_indexid = foreign_index_id
    FROM esp.crawlprojectjob
    WHERE id = @crawlprojectjob_id;

    IF @projectid IS NULL
    BEGIN
        SET @returnresult = N'crawlprojectjob_id not found.';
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
      
        --step b. getting failed documents from [esp].[crawlprojectjob_transactiondetail] - crawl_failed

        -- duplicated otdataid will be skipped
        -- SELECT IN Version
        -- INSERT INTO [esp].[staging_crawlprojectjob_backlog] 
        --(   
        --    [session_id],
        --    foreign_record_id,
        --    foreign_record_tablename,
        --    crawlprojectjob_id,
        --    projectid,

        --    sourcelocation,
        --    sourcelocation_from_project,
        --    otdataid,
        --    filelength_from_project,
        --    textlength_from_project,
        --    otdataname_from_project,
        --    otparentid_from_project,
        --    status
        --)
        --SELECT
        --    @session_id,
        --    id,
        --    'esp.projectjob_transactiondetail',
        --    @crawlprojectjob_id,
        --    @projectid,

        --    sourcelocation,
        --    sourcelocation,
        --    otdataid,
        --    extractedfilelength,
        --    extractedtextlength,
        --    otdataname,
        --    otparentid,
        --    status
        --FROM
        --(
        --    SELECT *,
        --           ROW_NUMBER() OVER
        --           (
        --               PARTITION BY otdataid
        --               ORDER BY id DESC
        --           ) AS rownumber
        --    FROM [LINKED_ESPCUSTOMAPPLICATION]
        --         .[ESPCustomApplication]
        --         .[esp].[projectjob_transactiondetail]
        --    WHERE projectid = @projectid
        --      AND [status] COLLATE DATABASE_DEFAULT IN (SELECT [status] COLLATE DATABASE_DEFAULT FROM [srp].[statuslist] where [nature] = 'd1_failed' )
        --      AND id > @last_indexid
        --) t
        --WHERE rownumber = 1;
        
         INSERT INTO esp.staging_crawlprojectjob_backlog
        (
            session_id,
            foreign_record_id,
            foreign_record_tablename,
            crawlprojectjob_id,
            projectid,
            sourcelocation,
            sourcelocation_from_project,
            otdataid,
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
            pjt.id,
            'esp.projectjob_transactiondetail',
            @crawlprojectjob_id,
            @projectid,
            pjt.sourcelocation,
            pjt.sourcelocation,
            pjt.otdataid,
            pjt.extractedfilelength,
            pjt.extractedtextlength,
            pjt.otdataname,
            pjt.otparentid,
            pjt.status,
            @agentjob_id
        FROM
        (
            --------------------------------------------------------
            -- Step 1: Deduplicate per otdataid (latest id)
            --------------------------------------------------------
            SELECT *
            FROM
            (
                SELECT
                    t.*,
                    ROW_NUMBER() OVER
                    (
                        PARTITION BY t.otdataid
                        ORDER BY t.id DESC
                    ) AS rownumber
                FROM 
						--[LINKED_ESPCUSTOMAPPLICATION].
                     --[ESPCustomApplication].
                     .[esp].[projectjob_transactiondetail] t
                WHERE 
                        t.projectid = @projectid
                    AND t.agentjob_id_recrawl is null 
                  --AND t.id > @last_indexid
            ) x
            WHERE x.rownumber = 1
        ) pjt
        ------------------------------------------------------------
        -- Step 2: Join to status list
        ------------------------------------------------------------
        INNER JOIN srp.statuslist s
            ON pjt.status COLLATE DATABASE_DEFAULT = s.status COLLATE DATABASE_DEFAULT
           AND s.nature = 'd1_failed'
        ;

        --ALTER TABLE srp.statuslist
        --ALTER COLUMN status NVARCHAR(50)
        --COLLATE <same_collation_as_remote>;
         SET @rowcount =  @@ROWCOUNT;

         IF @rowcount > 0 AND @agentjob_id IS NOT NULL
            BEGIN
                UPDATE td
                SET 
                    agentjob_id_recrawl = @agentjob_id
                FROM 
                    [esp].[projectjob_transactiondetail] td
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
