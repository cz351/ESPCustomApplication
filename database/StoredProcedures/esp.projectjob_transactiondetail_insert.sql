USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

/******
Parameters:
    @projectid
        D1 Project ID defined upon project creation by Pingar
        (unique running number per project)

Caller:
    SQL Agent Job 
    - Repeatedly invoked every 2 mins interval to refresh table [esp].[prepare_projectjob_transactiondetail]
	  (if previous execution still running, wait until finish to invoke new)

Purpose:
    Populates [esp].[prepare_projectjob_transactiondetail] table to record down the D1 ingestion status for each document

Comments:
	-- docstatus: exclude FileCrawler entries (Source Table: AuthenticationType=1)
	-- latestrow: select latest entry in docstatus based on DocumentStep table Timestamp
			-- Job.StepId=1 > Crawler
			-- Job.StepId=2 > Processor
			-- Job.StepId=3 > Publisher
			-- When there exist other StepId number -> Error
	-- INSERT entry into project_transactiondetail table when status is different for same item
	-- skip insertion when same status for same project_crawleditem_id & projectid already exist
    -- batch selection with batchsize = 10000 to prevent long transaction
 ******/
CREATE PROCEDURE [esp].[projectjob_transactiondetail_insert]
	-- Add the parameters for the stored procedure here
	@projectid bigint,
	@returnresult NVARCHAR(200) = NULL OUTPUT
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

    ------------------------------------------------------------
    -- Messages
    ------------------------------------------------------------
	DECLARE @Message_D1ProjectDBNotExist NVARCHAR(50) = N'D1 Project DB does not exist: ',
			@Message_UpdateTableError NVARCHAR(70) = N'Update projectjob_transactiondetail table failed for project id: ';

    ------------------------------------------------------------
    -- Variables
    ------------------------------------------------------------
	DECLARE 
			@spreturn     INT,
            @logmessage NVARCHAR(4000)
            ;

	-- dynamically access D1 project DB via @D1projectdb
	DECLARE @D1projectdb NVARCHAR(50) = CONCAT('project-', @projectid);

    ------------------------------------------------------------
    -- Input validation: verify if @D1projectdb exists
    ------------------------------------------------------------
    IF NOT EXISTS
    (
        SELECT 1
        FROM [master].[sys].[databases]
        WHERE [name] = @D1projectdb
    )
		BEGIN
			SET @returnresult = CONCAT(@Message_D1ProjectDBNotExist, @D1projectdb)
			RETURN -1;
		END
	------------------------------------------------------------
    -- Construct SQL string
    ------------------------------------------------------------
        DECLARE @sqlTemplate_lastestingestionstatus NVARCHAR(MAX) =
        N'
        DECLARE @last_docid BIGINT = 0,
                @new_last_docid BIGINT = 0,
                @batchsize INT = 10000,
                @source_rows BIGINT = 0,
                @rows_inserted BIGINT = 0,
				@batchnumber INT = 0,
				@maxbatches INT = 300,
				@max_docid BIGINT = 0;
                
        SET @total_rows = 0;
		SET @maxbatches_reached = 0;
		SELECT @max_docid = MAX(vci.Id)
		FROM {{DB}}.[dbo].[vCrawledItem] vci
        WHERE vci.AuthenticationType <> 1
            AND EXISTS
            (
                SELECT 1
                FROM {{DB}}.[dbo].[DocumentStep] ds
                WHERE ds.DocumentId = vci.Id
            )

        DECLARE @source_batch TABLE
        (
            DocumentId BIGINT NOT NULL PRIMARY KEY
        );
        WHILE 1 = 1
        BEGIN
			SET @batchnumber += 1;

			IF @batchnumber > @maxbatches
			BEGIN
				SET @maxbatches_reached = 1;
				BREAK;
			END;

            DELETE FROM @source_batch;
            INSERT INTO @source_batch
            (
                DocumentId
            )
            SELECT TOP (@batchsize)
                vci.Id
            FROM {{DB}}.[dbo].[vCrawledItem] vci
            WHERE vci.AuthenticationType <> 1
              AND vci.Id > @last_docid
			  AND vci.Id <= @max_docid
              AND EXISTS
              (
                  SELECT 1
                  FROM {{DB}}.[dbo].[DocumentStep] ds
                  WHERE ds.DocumentId = vci.Id
              )
            ORDER BY vci.Id ASC;

            SELECT
                @source_rows = COUNT(*),
                @new_last_docid = MAX(DocumentId)
            FROM @source_batch;

            IF @source_rows = 0
                BREAK;

            ;WITH docstatus AS
            (
                SELECT
                    ds.DocumentId,
                    JSON_VALUE(vci.Properties, ''$.OpenText_Id'')       AS otdataid,
                    JSON_VALUE(vci.Properties, ''$.OpenText_NAME'')     AS otdataname,
                    JSON_VALUE(vci.Properties, ''$.OpenText_ParentId'') AS otparentid,
                    vci.Properties,
                    vci.SourceLocation,
                    vci.FileLength,
                    vci.TextLength,
                    ds.Status,
                    j.StepId,
                    ds.Timestamp
                FROM @source_batch b
                JOIN {{DB}}.[dbo].[DocumentStep] ds
                    ON ds.DocumentId = b.DocumentId
                JOIN {{DB}}.[dbo].[Job] j
                    ON ds.AgentId = j.Id
                JOIN {{DB}}.[dbo].[vCrawledItem] vci
                    ON vci.Id = ds.DocumentId
                WHERE vci.AuthenticationType <> 1
            ),
            latestrow AS
            (
                SELECT
                    @projectid AS projectid,
                    SourceLocation,
                    DocumentId AS project_crawleditem_id,
                    otdataid,
                    otdataname,
                    otparentid,
                    Properties,
                    FileLength,
                    TextLength,
                    Status AS project_crawleditem_status_id,
                    CAST(CASE
                        WHEN StepId = 1 AND Status = 3         THEN N''crawler failed''
                        WHEN StepId = 1 AND Status IN (2,4)    THEN N''crawler success''
                        WHEN StepId = 2 AND Status = 3         THEN N''processor failed''
                        WHEN StepId = 2 AND Status IN (2,4)    THEN N''processor success''
                        WHEN StepId = 3 AND Status = 3         THEN N''publisher failed''
                        WHEN StepId = 3 AND Status IN (2,4)    THEN N''publisher success''
                    END AS NVARCHAR(50)) status,
                    Timestamp AS pingardatetimecreated,
                    @corr_id as correlation_id
                FROM
                (
                    SELECT
                        docs.*,
                        ROW_NUMBER() OVER
                        (
                            PARTITION BY docs.DocumentId
                            ORDER BY docs.Timestamp DESC
                        ) AS rn
                    FROM docstatus docs
                ) D1docs
                WHERE rn = 1
            )
            INSERT INTO [esp].[projectjob_transactiondetail]
            (
                projectid,
                project_crawleditem_id,
                otdataid,
                properties,
                project_crawleditem_status_id,
                status,
                pingardatetimecreated,
                sourcelocation,
                extractedfilelength,
                extractedtextlength,
                otdataname,
                otparentid,
                correlation_id
            )
            SELECT
                @projectid,
                src.project_crawleditem_id,
                src.otdataid,
                src.properties,
                src.project_crawleditem_status_id,
                src.status,
                src.pingardatetimecreated,
                src.SourceLocation,
                src.FileLength,
                src.TextLength,
                src.otdataname,
                src.otparentid,
                src.correlation_id
            FROM latestrow src
            LEFT JOIN [esp].[projectjob_transactiondetail] tgt
                ON tgt.projectid = @projectid
                AND tgt.project_crawleditem_id = src.project_crawleditem_id
                AND tgt.status = src.status
            WHERE src.status IS NOT NULL
                AND tgt.projectid IS NULL;

            SELECT @rows_inserted = @@ROWCOUNT;

            SET @total_rows = @total_rows + @rows_inserted;

            SET @last_docid = @new_last_docid;

        END;
        ';

        --Replace {DB} Name
        SET @sqlTemplate_lastestingestionstatus = 
        REPLACE(
                @sqlTemplate_lastestingestionstatus,
                N'{{DB}}',
                QUOTENAME(@D1projectdb)
            ); 
	----------------------------------------------------
    -- Validate script
    ----------------------------------------------------
    IF [srp].[fn_validate_exec_script](@sqlTemplate_lastestingestionstatus) = 0
    BEGIN
        
        SET @logmessage = CONCAT(
            N'Job blocked due to unsafe script. ',
            N', script:', @sqlTemplate_lastestingestionstatus
        );

        SET @returnresult = @logmessage;

        EXEC [srp].[audit_insertlog]
            @loglevel        = @level_error,
            @message         = @logmessage,
            @procname        = @proc;

        RETURN -1;
    END;

    ----------------------------------------------------
    -- Execute SQL script
    ----------------------------------------------------
	BEGIN TRY
	DECLARE @rowcount INT = 0,
			@batchlimit_reached BIT = 0;
		EXEC sp_executesql @sqlTemplate_lastestingestionstatus,
			N'@projectid BIGINT, @corr_id UNIQUEIDENTIFIER, @total_rows BIGINT OUTPUT, @maxbatches_reached BIT OUTPUT',
			@projectid = @projectid,
            @corr_id = @corr_id,
            @total_rows = @rowcount OUTPUT,
			@maxbatches_reached = @batchlimit_reached OUTPUT;

			IF @rowcount > 0
				SET @logmessage = 
					CONCAT('inserted new entries for project ', @projectid, ', rowcount: ', CAST(@rowcount AS NVARCHAR(10)));
			ELSE
				SET @logmessage = 
					CONCAT('no new entry for project ', @projectid); 

			IF @batchlimit_reached = 1
				SET @logmessage =
					CONCAT('max batch limit reached! ', @logmessage);

            SET @returnresult = @logmessage;

			EXEC [srp].[audit_insertlog]
					@loglevel = @level_info,
                    @message = @logmessage,
                    @procname = @proc;
		RETURN @rowcount;
	END TRY
	BEGIN CATCH
     IF XACT_STATE() <> 0
        ROLLBACK;
		----------------------------------------------------
        -- Exception handling
        ----------------------------------------------------
        DECLARE @errormessage NVARCHAR(4000) = CONCAT(@Message_UpdateTableError, @projectid, ' - ', ERROR_MESSAGE())
        EXEC @spreturn = srp.audit_insertlog @loglevel = @level_error, @procname = @proc, @message = @errormessage;
		RETURN @spreturn * -1
	END CATCH
END


GO
