USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

/***********************************************************************
[260623] no more self LinkedServer to mitigate long running query

Procedure:  opentext.sp_alldocumentnodes_with_filepath

Purpose:
    - Retrieve document nodes under a source location
    - Build full folder paths

Parameters:
    @sourcelocation  BIGINT
    @returnresult    NVARCHAR(200)   OUTPUT

Notes:
for OpenText tables indexes:
a. Only ADD nonclustered indexes.

***********************************************************************/
CREATE PROCEDURE [opentext].[crawlprojectjob_populatebacklog_initilization_data]
(
    @sourcelocation BIGINT,
    @crawlprojectjob_id BIGINT,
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

        
     DECLARE 
        @backlognature_initializated  NVARCHAR(50) = 'full',
        @backlognature_crawlmissing  NVARCHAR(50) = 'crawlmissing',
        @runningstatus_incremental  NVARCHAR(50) = 'incremental'

    DECLARE 
        @batchinsertionsize INT = 10000,
        @lastdataid BIGINT = 0,
        @rowsinserted INT = 0,
	    @rowcount  INT = 0,
        @projectid BIGINT,
        @logmessage NVARCHAR(4000),
        @spreturn INT
        ;

    BEGIN TRY
        SELECT
            @projectid = projectid
        FROM esp.crawlprojectjob
        WHERE id = @crawlprojectjob_id;

            IF @projectid IS NULL
            BEGIN
                SET @returnresult = N'projectid not found.';
                RETURN -1;
            END;
    
                --------------------------------------------------------------------
                -- Load document nodes - single insert approach - ideas for records less than 30k at one go
                --------------------------------------------------------------------
                --INSERT INTO [esp].[staging_crawlprojectjob_backlog] 
                --(
                --    sourcelocation,
                --    otdataid,
                --    parentid,
                --    otsubtype,
                --    otdataname,
                --    otversion,
                --    otfilelength,
                --    otdatetimecreated,
                --    otdatetimelastupdated,

                --    crawlprojectjob_id,
                --    [session_id],
                --    [projectid],
                --    [correlation_id],
                --    [nature]
                --)
                --SELECT
                --    @sourcelocation,
                --    dt.DataID,
                --    dt.ParentID,
                --    dt.SubType,
                --    dt.Name,
                --    dt.VersionNum,
                --    dv.DataSize,
                --    dt.CreateDate,
                --    dt.ModifyDate,

                --    @crawlprojectjob_id,
                --    @session_id,
                --    @projectid,
                --    @corr_id,
                --    @backlognature_initializated
                --FROM [csdb].[otcs].[DTreeAncestors] AS dta
                --INNER JOIN [csdb].[otcs].[DTree] AS dt
                --    ON dt.DataID = dta.DataID
                --   AND dt.SubType IN (144, 749, 5573)      -- Document, Email, Wiki
                --   AND dt.Deleted = 0
                --LEFT JOIN csdb.otcs.DVersData AS dv
                --    ON dv.DocID   = dt.DataID
                --   AND dv.Version = dt.VersionNum
                --   AND dv.VerType IS NULL
                --WHERE dta.AncestorID = @sourcelocation
                --  AND dta.DataID <> dta.AncestorID;        -- exclude source location
                ----ORDER BY dv.DataSize ASC;


                --------------------------------------------------------------------
                -- 1. Load document nodes - batch insert approach 
                --------------------------------------------------------------------

                -- temp table to capture inserted IDs
                DECLARE @inserted TABLE
                (
                    dataid BIGINT
                );

                WHILE 1 = 1
                BEGIN
                    DELETE FROM @inserted;   -- reset batch capture

                    INSERT INTO [esp].[staging_crawlprojectjob_backlog]
                    (
                        sourcelocation,
                        otdataid,
                        parentid,
                        otsubtype,
                        otdataname,
                        otversion,
                        otfilelength,
                        otdatetimecreated,
                        otdatetimelastupdated,
                        crawlprojectjob_id,
                        session_id,
                        projectid,
                        correlation_id,
                        nature
                    )
                    OUTPUT inserted.otdataid INTO @inserted(dataid)  -- capture inserted rows
                    SELECT TOP (@batchinsertionsize)
                        @sourcelocation,
                        dt.DataID,
                        dt.ParentID,
                        dt.SubType,
                        dt.Name,
                        dt.VersionNum,
                        dv.DataSize,
                        dt.CreateDate,
                        dt.ModifyDate,
                        @crawlprojectjob_id,
                        @session_id,
                        @projectid,
                        @corr_id,
                        @backlognature_initializated
                    FROM [OTCS].[otcs].[DTreeAncestors] dta
                    --FROM [csdb].[otcs].[DTreeAncestors] dta [QA/Prod]
                    INNER JOIN [OTCS].[otcs].[DTree] dt
                    --INNER JOIN [csdb].[otcs].[DTree] dt [QA/Prod]
                        ON dt.DataID = dta.DataID
                       AND dt.SubType IN (144, 749, 5573)
                       AND dt.Deleted = 0
                    --LEFT JOIN [csdb].[otcs].[DVersData] dv [QA/Prod]
                    LEFT JOIN [OTCS].[otcs].[DVersData] dv
                        ON dv.DocID   = dt.DataID
                       AND dv.Version = dt.VersionNum
                       AND dv.VerType IS NULL
                    WHERE dta.AncestorID = @sourcelocation
                      AND dta.DataID <> dta.AncestorID
                      AND dta.DataID > @lastdataid
                    ORDER BY dta.DataID ASC;

                    SET @rowsinserted = @@ROWCOUNT;
                    SET @rowcount = @rowcount + @rowsinserted;

                    IF @rowsinserted = 0 BREAK;

                    ------------------------------------------------------------
                    -- advance cursor WITHOUT querying OTCS again
                    ------------------------------------------------------------
                    SELECT @lastdataid = MAX(dataid)
                    FROM @inserted;

                    ------------------------------------------------------------
                    -- optional throttle
                    ------------------------------------------------------------
                    -- WAITFOR DELAY '00:00:00.050';
                END;



                SET @logmessage = CONCAT (
                                        N' INSERT INTO #distinct_doc_nodes. row affected:', 
                                        CAST(@rowcount AS NVARCHAR(10)),
                                        ',source location:',
                                         CAST(@sourcelocation AS NVARCHAR(10))
                                    );
                 EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;			


                --------------------------------------------------------------------
                --2. Remove stale blacklist entries (node updated since blacklist)
                --   Re-Actived nodes from blacklisted if there are changes 
                --------------------------------------------------------------------
                DELETE bn
                FROM [esp].[blacklisted_nodes] AS bn
                INNER JOIN [esp].[staging_crawlprojectjob_backlog]  AS d
                    ON d.otdataid = bn.otdataid
                WHERE
                    d.otdatetimelastupdated IS NOT NULL
                    AND bn.otdatetimelastupdated IS NOT NULL
                    AND d.otdatetimelastupdated > bn.otdatetimelastupdated;

                 SET @rowcount = @@ROWCOUNT;

                SET @logmessage = CONCAT (
                                        N' delete from blacklisted_nodes. row affected:', 
                                        CAST(@rowcount AS NVARCHAR(10)),
                                        ',source location:',
                                            CAST(@sourcelocation AS NVARCHAR(10))
                                    );
                 EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;			

              --------------------------------------------------------------------
              --3. Remove node (s) which blackedlisted of file extension
              --   blacked file extension saved in [srp].[configuration] table with key = 'CFG_ESP_Index_FileExtension_blackedlisted' 
              --   1.insert into [esp].[blacklisted_nodes] table with blackedlisted_status = 'blackedlisted_fileextension'
              --   2.remove from [esp].[staging_crawlprojectjob_backlog] with thoses blackedlisted file extension
              --------------------------------------------------------------------



            SET @returnresult = 'data preparation done'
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
