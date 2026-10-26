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
CREATE PROCEDURE [esp].[crawlprojectjob_preparebacklog_initilization_insertbacklog]
(
    @crawlprojectjob_id BIGINT,
    @sourcelocation BIGINT,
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
        @backlognature_initializated  NVARCHAR(50) = 'initialized',
        @backlognature_crawlmissing  NVARCHAR(50) = 'crawlmissing',
        @runningstatus_incremental  NVARCHAR(50) = 'incremental'
        ;

        DECLARE
        @batchsize INT = 10000,
          -- Cursor for ordering (must match ORDER BY)
        @lastfilelength BIGINT = -1,
        @lastdataid BIGINT = 0,
          --
        @rowsinserted INT = 0,
        @spreturn     INT,
        @rowcount INT = 0,
        @logmessage NVARCHAR(4000),
        @projectid BIGINT
        ;
    --------------------------------------------------------------------
    -- Main processing
    --------------------------------------------------------------------
        BEGIN TRY       
                    -- Capture inserted rows per batch
                    DECLARE @inserted TABLE
                    (
                        otfilelength BIGINT,
                        otdataid BIGINT
                    );

                    WHILE 1 = 1
                    BEGIN
                        DELETE FROM @inserted;

                        INSERT INTO [esp].[crawlprojectjob_backlog]
                        (
                            crawlprojectjob_id,
                            correlation_id,
                            nature,
                            sourcelocation,
                            otdataid,
                            parentid,
                            otsubtype,
                            otdataname,
                            otversion,
                            otfilelength,
                            otdatetimelastupdated,
                            otdatetimecreated,
                            otancestor
                        )
                        OUTPUT inserted.otfilelength, inserted.otdataid
                        INTO @inserted(otfilelength, otdataid)
                        SELECT TOP (@batchsize)
                            @crawlprojectjob_id,
                            @corr_id,
                            d.[nature],
                            d.sourcelocation,
                            d.otdataid,
                            d.parentid,
                            d.otsubtype,
                            d.otdataname,
                            d.otversion,
                            d.otfilelength,
                            d.otdatetimelastupdated,
                            d.otdatetimecreated,
                            CASE
                                WHEN p.folderpath IS NULL OR p.folderpath = ''
                                    THEN d.otdataname
                                ELSE p.folderpath + '\' + d.otdataname
                            END AS otancestor
                        FROM [esp].[staging_crawlprojectjob_backlog] AS d
                        LEFT JOIN [esp].[staging_crawlprojectjob_backlog_folder] AS p
                            ON p.folderid = d.parentid
                           AND p.crawlprojectjob_id = d.crawlprojectjob_id
                           AND p.session_id = d.session_id
                        WHERE
                            d.crawlprojectjob_id = @crawlprojectjob_id
                            AND d.session_id = @session_id
                            AND d.sourcelocation = @sourcelocation
                            AND
                            (
                                  (d.otfilelength > @lastfilelength)
                               OR (d.otfilelength = @lastfilelength AND d.otdataid > @lastdataid)
                            )
                        ORDER BY
                            CASE WHEN d.otfilelength IS NULL THEN 1 ELSE 0 END,  -- NULL last
                            d.otfilelength ASC,
                            d.otdataid ASC
                        OPTION (MAXDOP 1);

                        SET @rowsinserted = @@ROWCOUNT;
                        SET @rowcount = @rowcount + @rowsinserted;

                        IF @rowsinserted = 0 BREAK;

                        ------------------------------------------------------------
                        -- Advance cursor (IMPORTANT: must match ORDER BY)
                        ------------------------------------------------------------
                        SELECT TOP 1
                            @lastfilelength = otfilelength,
                            @lastdataid = otdataid
                        FROM @inserted
                        ORDER BY
                            CASE WHEN otfilelength IS NULL THEN 1 ELSE 0 END DESC,
                            otfilelength DESC,
                            otdataid DESC;
                        ------------------------------------------------------------
                        -- Optional throttle (prevent pressure)
                        ------------------------------------------------------------
                        -- WAITFOR DELAY '00:00:00.050';
                    END;
                  ---batch insertion end--------------------------
                    

                --below INSERT INTO works for less than <50K reocrds
                --it tested as well, 
                --we are expecting data <1m for each sourcelocation, anything above, required activated batch insertion
                --comment start
                   -- INSERT INTO [esp].[crawlprojectjob_backlog]
                   -- (
                   -- crawlprojectjob_id,
                   -- correlation_id,
                   -- nature,
                   -- sourcelocation,
                   -- otdataid,
                   -- parentid,
                   -- otsubtype,
                   -- otdataname,
                   -- otversion,
                   -- otfilelength,
                   -- otdatetimelastupdated,
                   -- otdatetimecreated,
                   -- otancestor
                   --)
                   -- SELECT
                   --     @crawlprojectjob_id,
                   --     @corr_id,
                   --     [nature],
                   --     d.sourcelocation,
                   --     d.otdataid,
                   --     d.parentid,
                   --     d.otsubtype,
                   --     d.otdataname,
                   --     d.otversion,
                   --     d.otfilelength,
                   --     d.otdatetimelastupdated,
                   --     d.otdatetimecreated,
                   --     CASE
                   --         WHEN p.folderpath IS NULL OR p.folderpath = ''
                   --             THEN d.otdataname
                   --         ELSE p.folderpath + '\' + d.otdataname
                   --     END AS otancestor
                   -- FROM [esp].[staging_crawlprojectjob_backlog]  AS d
                   -- LEFT JOIN [esp].[staging_crawlprojectjob_backlog_folder] AS p
                   --     ON p.folderid = d.parentid AND
                   --        p.crawlprojectjob_id = d.crawlprojectjob_id AND
                   --        p.[session_id] = d.[session_id]
                   -- WHERE
                   --       d.crawlprojectjob_id  = @crawlprojectjob_id AND
                   --       d.session_id = @session_id AND
                   --       d.sourcelocation = @sourcelocation
                   -- ORDER BY
                   --  CASE WHEN d.otfilelength IS NULL THEN 1 ELSE 0 END, -- push NULLs last
                   --     d.otfilelength ASC, -- smaller files first
                   --     d.otdataid ASC  -- deterministic orde
                   -- OPTION (MAXDOP 1);

                   -- SET @rowcount = @@ROWCOUNT;
                --comment end

                SET @logmessage =
                N'INSERT INTO [esp].[crawlprojectjob_backlog]. '
                + N'crawlprojectjob_id=' + CAST(@crawlprojectjob_id AS NVARCHAR(20))
                + N', rowcount=' + CAST(@rowcount AS NVARCHAR(20)) 
                ;
                EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;
                                         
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
