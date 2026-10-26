USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
-- =============================================
-- Author:		<Author,,Name>
-- Create date: <Create Date,,>
-- Description:	<Description,,>
-- =============================================
CREATE PROCEDURE [esp].[crawlprojectjob_transaction_upsert]
    @id BIGINT = NULL,
    @crawlprojectjob_id BIGINT NULL,
    @foreign_index_id BIGINT = NULL,
    @datetimecreated DATETIME = NULL,
    @status NVARCHAR(100),
    @out_id BIGINT OUTPUT
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
     ------------------------------------------------------------
    -- Context & logging
    ------------------------------------------------------------
    DECLARE
        @proc          SYSNAME = OBJECT_SCHEMA_NAME(@@PROCID) + '.' + OBJECT_NAME(@@PROCID),
        @corr_id       UNIQUEIDENTIFIER =  NEWID(),
        @level_error INT = 1,
        @level_info  INT = 3,
        @level_trace INT = 5;

    EXEC sys.sp_set_session_context @key = N'correlationid', @value = @corr_id;
    
    --------------------------------------------------------------------
    -- Messages
    --------------------------------------------------------------------
    DECLARE @Message_invalidParamters NVARCHAR(200) =
        N'Invalid parameters. @otdataid cannot be null.';

    DECLARE 
	    @rowcount  INT = 0, 
        @logmessage NVARCHAR(4000),
        @spreturn INT
        ;


 BEGIN TRY
    IF @id IS NULL OR @id <= 0
    BEGIN
        INSERT INTO esp.crawlprojectjob_transaction (projectid, foreign_index_id, status)
        VALUES (@crawlprojectjob_id, @foreign_index_id, @status);

        set @rowcount = @@ROWCOUNT
         SET @logmessage = CONCAT (
                            N'ecord created',
                            ',crawlprojectjob_id:', CAST(@crawlprojectjob_id AS NVARCHAR(10)),
                            ',foreign_index_id:', CAST(@foreign_index_id AS NVARCHAR(10)),
                            ',rowcount:', @rowcount
                            );
            EXEC srp.audit_insertlog @loglevel = @level_info,  @procname = @proc,  @message = @logmessage;
        SET @out_id = CAST(SCOPE_IDENTITY() AS BIGINT);
    END


    -------------there will be no update scenarios currently------------------------------
    ELSE
    BEGIN
        UPDATE esp.crawlprojectjob_transaction
        SET 
            projectid = @crawlprojectjob_id,
            foreign_index_id = @foreign_index_id,
            datetimecreated = COALESCE(@datetimecreated, datetimecreated),
            status = @status
        WHERE id = @id;

        SET @out_id = @id;
    END
    -------------there will be no update scenarios currently------------------------------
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

END

GO
