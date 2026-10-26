USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

/*
Procedure:
    srp.maintenance

Purpose:
    Routine maintenance cleanup for SRPCustomApplication.
    - Truncates archive and temp tables completely
    - Deletes agentjob rows 
    - Designed to run every 6 months via agentjobtemplate (triggertype = auto)

Tables affected:
    TRUNCATE:
        esp.archived_crawlprojectjob
        srp.auditlog
        esp.TempXMLFromActivator
        esp.archived_crawlprojectjob_backlog
        esp.archived_crawlprojectjob_transactiondetail
        esp.archived_projectjob_transactiondetail

    DELETE:
        srp.agentjob
*/

CREATE   PROCEDURE [srp].[customtable_maintenance_shortterm]
(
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


    --==========================================================================
    -- Variables
    --==========================================================================
       DECLARE 
        @rentention_days_info INT = 60,
        @rentention_days_trace INT = 7, 
	    @rowcount  INT = 0,
        @logmessage NVARCHAR(4000),
        @spreturn INT
        ;

    BEGIN TRY
     

        --==========================================================================
        -- TRUNCATE srp.auditlog
        -- Note: must log BEFORE truncating as truncate wipes this table too
        --==========================================================================

        DELETE FROM srp.auditlog
        WHERE datetimecreated < DATEADD (DAY,@rentention_days_info * -1,GETDATE())
        ;
        SET @rowcount = @@ROWCOUNT;

        DELETE FROM srp.translog
        WHERE datetimecreated < DATEADD (DAY,@rentention_days_trace * -1,GETDATE())
        ;
        SET @rowcount = @rowcount + @@ROWCOUNT;

        --==========================================================================
        -- DELETE agentjob rows
        -- Only delete terminal states to avoid removing active/running jobs
        --==========================================================================
        DELETE FROM srp.agentjob
        WHERE 
            status IN (N'completed', N'failed')
         AND datetimecreated < DATEADD (DAY,@rentention_days_info * -1,GETDATE())
         ;
        SET @rowcount = @rowcount + @@ROWCOUNT;

        ---------------------------------------------------------------------------
        --delete passchanges
        ---------------------------------------------------------------------------
        --DELETE FROM [esp].[PastChanges]
        --WHERE recordcreationdate <= DATEADD (DAY,@rentention_days_info * -1,GETDATE())
        --;      
        --SET @rowcount = @rowcount + @@ROWCOUNT;

        --SET @logmessage = CONCAT(
        --        'deleted rows. ',
        --        'rowcount=', CAST(@rowcount AS NVARCHAR(20))
        --    );
        --EXEC srp.audit_insertlog @loglevel = @level_info,@procname = @proc, @message = @logmessage;			

        --==========================================================================
        -- Completion log
        --==========================================================================
        SET @returnresult = 'done';
        RETURN @rowcount;

    END TRY

    BEGIN CATCH
        --==========================================================================
        -- Error handling
        --==========================================================================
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
