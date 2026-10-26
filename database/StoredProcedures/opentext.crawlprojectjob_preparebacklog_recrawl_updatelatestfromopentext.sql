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
CREATE PROCEDURE [opentext].[crawlprojectjob_preparebacklog_recrawl_updatelatestfromopentext]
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
            @projectid BIGINT,
            @logmessage NVARCHAR(4000),
            @spreturn INT
            ;
    --------------------------------------------------------------------
    -- Main processing
    --------------------------------------------------------------------
    BEGIN TRY       
               
                 UPDATE distinct_doc_nodes 
                SET
                    --sourcelocation = dta.AncestorID, --can not get the AncestorID from openText, it will always return 2000
                    parentid = dt.ParentID,
                    otsubtype = dt.SubType,
                    otdataname = dt.Name,
                    otversion = dt.VersionNum,
                    otfilelength = dv.DataSize,
                    otdatetimecreated = dt.CreateDate,
                    otdatetimelastupdated = dt.ModifyDate,
                    otdatastatus =
                        CASE
                            WHEN dt.DataID IS NULL THEN 'deleted'
                            ELSE
                                STUFF(
                                    CONCAT(
                                        CASE 
                                            WHEN dta.AncestorID <> TRY_CAST(distinct_doc_nodes.sourcelocation_from_project AS BIGINT)
                                            THEN ',source_location_changed'
                                            ELSE ''
                                        END,
                                        CASE 
                                            WHEN dv.DataSize <> distinct_doc_nodes.filelength_from_project
                                            THEN ',data_size_changed'
                                            ELSE ''
                                        END,
                                        CASE 
                                            WHEN dt.ParentID <> distinct_doc_nodes.otparentid_from_project
                                            THEN ',data_parent_changed'
                                            ELSE ''
                                        END,
                                        CASE 
                                            WHEN dt.Name COLLATE DATABASE_DEFAULT <> distinct_doc_nodes.otdataname_from_project COLLATE DATABASE_DEFAULT
                                            THEN ',data_name_changed'
                                            ELSE ''
                                        END
                                    ),
                                    1, 1, ''   -- remove leading comma
                                )
                        END            
                    FROM [esp].[staging_crawlprojectjob_backlog] AS distinct_doc_nodes
                LEFT JOIN (
                        SELECT a.DataID,
                                   MAX(a.AncestorID) AS AncestorID
                            --FROM [csdb].[otcs].[DTreeAncestors] a [QA/Prod]
                            FROM [OTCS].[otcs].[DTreeAncestors] a 
                            --INNER JOIN [csdb].[otcs].[DTree] d [QA/Prod]
                            INNER JOIN [OTCS].[otcs].[DTree] d
                                ON d.DataID = a.AncestorID
                            WHERE d.ParentID IS NULL OR d.ParentID IN (0, -1)
                            GROUP BY a.DataID
                ) AS dta
                    ON distinct_doc_nodes.otdataid = dta.DataID
                LEFT JOIN 
                    --[csdb].[otcs].[DTree] AS dt  [QA/Prod]
                    [OTCS].[otcs].[DTree] AS dt 
                    ON dt.DataID = distinct_doc_nodes.otdataid
                   AND dt.SubType IN (144, 749, 5573)
                   AND dt.Deleted = 0
                LEFT JOIN 
                    --[csdb].[otcs].[DVersData] AS dv  [QA/Prod]
                    [OTCS].[otcs].[DVersData] AS dv
                    ON dv.DocID = dt.DataID
                   AND dv.Version = dt.VersionNum
                   AND dv.VerType IS NULL
                WHERE
                    distinct_doc_nodes.otdatastatus IS NULL
                    AND [session_id] =  @session_id
                    AND crawlprojectjob_id = @crawlprojectjob_id
                    AND foreign_agentjob_id = @agentjob_id
                    ;

          SET @rowcount = @@ROWCOUNT;
          SET @logmessage = CONCAT (
                            N'Updated failed nodes againest with opentext live db. @crawlprojectjob_id:', 
                            CAST(@crawlprojectjob_id AS NVARCHAR(10)),
                            ' rowcount:',CAST(@rowcount AS NVARCHAR(10))
                            );

           EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;			
         
        SET @returnresult = 'latest node information from opentext updated.';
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
