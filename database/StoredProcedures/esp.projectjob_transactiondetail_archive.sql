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
    - TBD

Purpose:
    - Archive entries from [esp].[projectjob_transactiondetail] to [esp].[archived_projectjob_transactiondetail]
	- Delete and insert affected rows based on supplied @projectid
 ******/
CREATE PROCEDURE [esp].[projectjob_transactiondetail_archive] 
	-- Add the parameters for the stored procedure here
	@projectid bigint,
	@returnresult NVARCHAR(200) = NULL OUTPUT
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	------------------------------------------------------------
    -- Messages
    ------------------------------------------------------------
    DECLARE @Message_D1ProjectNoEntry NVARCHAR(50) = N'No existing entries to achive for D1 Project: ',
			@Message_ArchiveTableError NVARCHAR(70) = N'Archive projectjob_transactiondetail table failed for project id: ';

	------------------------------------------------------------
    -- Variables
    ------------------------------------------------------------
	DECLARE @proc SYSNAME = OBJECT_SCHEMA_NAME(@@PROCID) + '.' + OBJECT_NAME(@@PROCID),
			@corr_id UNIQUEIDENTIFIER =  COALESCE(CAST(SESSION_CONTEXT(N'correlationid') AS UNIQUEIDENTIFIER),NEWID()),
			@level_error INT = 1,
			@level_info  INT = 3,
			@level_trace INT = 5;

	DECLARE
        @spreturn     INT,
        @logmessage NVARCHAR(4000),
        @rowcount     INT = 0;

	------------------------------------------------------------
    -- Check if @projectid exists in table
    ------------------------------------------------------------
	IF NOT EXISTS
	(
		SELECT TOP 1 *
		FROM [esp].[projectjob_transactiondetail]
		WHERE projectid = @projectid
	)
		BEGIN
		SET @returnresult = CONCAT(@Message_D1ProjectNoEntry, @projectid)
			EXEC [srp].[audit_insertlog]
					@loglevel = @level_info,
					@message = @returnresult,
					@procname = @proc;
		RETURN 0;
		END
	
	------------------------------------------------------------
    -- Do the migration
    ------------------------------------------------------------
	BEGIN TRY
			DELETE 
			FROM [esp].[projectjob_transactiondetail]
			OUTPUT 
				deleted.[id]
				,deleted.[projectid]
				,deleted.[project_crawleditem_id]
				,deleted.[otdataid]
				,deleted.[properties]
				,deleted.[project_crawleditem_status_id]
				,deleted.[status]
				,deleted.[pingardatetimecreated]
				,deleted.[datetimecreated]
				,deleted.[sourcelocation]
				,deleted.[extractedfilelength]
				,deleted.[extractedtextlength]
				,deleted.[otdataname]
				,deleted.[otparentid]
			
			INTO [esp].[archived_projectjob_transactiondetail]
				(
					[projectjob_transactiondetail_id]
					,[projectid]
					,[project_crawleditem_id]
					,[otdataid]
					,[properties]
					,[project_crawleditem_status_id]
					,[status]
					,[pingardatetimecreated]
					,[projectjob_transactiondetail_datetimecreated]
					,[sourcelocation]
					,[extractedfilelength]
					,[extractedtextlength]
					,[otdataname]
					,[otparentid]
				)
			WHERE projectid = @projectid

			SET @rowcount = @@ROWCOUNT;
		-- logging
		SET @returnresult = 
				CONCAT('migrated project ', @projectid, ' records to [esp].[archived_projectjob_transactiondetail]. rowcount: ', CAST(@rowcount AS NVARCHAR(10)));
			
			EXEC [srp].[audit_insertlog]
					@loglevel = @level_info,
					@message = @returnresult,
					@procname = @proc;

		RETURN @rowcount;
	END TRY
	BEGIN CATCH
	----------------------------------------------------
    -- Exception handling
    ----------------------------------------------------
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

	END CATCH

END

GO
