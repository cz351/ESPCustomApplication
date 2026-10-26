USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE PROCEDURE [srp].[agentjob_autojobrunner]
(
	@run_from NVARCHAR(100) = '',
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
        @proc           SYSNAME           = OBJECT_SCHEMA_NAME(@@PROCID) + '.' + OBJECT_NAME(@@PROCID),
        @corr_id        UNIQUEIDENTIFIER  = NEWID(),
        @logmessage     NVARCHAR(4000),
        @insert_count   INT               = 0,
        @spreturn       INT,
        @level_error    INT = 1,
        @level_info     INT = 3,
        @level_trace    INT = 5;

    EXEC sys.sp_set_session_context 
        @key = N'correlationid', 
        @value = @corr_id;


   ------------------------------------------------------------
    -- Working Variable
    ------------------------------------------------------------
    DECLARE
	  @jobrun_name NVARCHAR(200) =  @run_from + @proc;

    BEGIN TRY

        ------------------------------------------------------------
        -- Temp table to capture inserted jobs
        ------------------------------------------------------------
        DECLARE @triggeredjobs TABLE
        (
            agentjobtemplate_id BIGINT PRIMARY KEY
        );

        ------------------------------------------------------------
        -- Insert agent jobs from template
        ------------------------------------------------------------
        INSERT INTO srp.agentjob
        (
            foreign_id,
            jobname,
            script,
            status,
            datetime_nextrun,
            correlation_id,
            createdfrom,
            foreign_table,
			remark
        )
        OUTPUT inserted.foreign_id
        INTO @triggeredjobs (agentjobtemplate_id)
        SELECT
            jt.id,
            jt.jobname,
            jt.script,
            N'activated',
            DATEADD(
                MINUTE,
                jt.occurs_in_every_minutes,
                jt.effective_start_date
            ),
            @corr_id,
            @proc,
            N'srp.agentjobtemplate',
			CONVERT (NVARCHAR(19),GETDATE(),120) + ' - ' + @jobrun_name + '[start to create and activate]'
        FROM srp.agentjobtemplate jt
        WHERE jt.triggertype = N'auto'
          AND jt.effective_start_date <= SYSDATETIME()
          AND jt.status = N'activated';

        SET @insert_count = @@ROWCOUNT;

        ------------------------------------------------------------
        -- Log insert result (guarded)
        ------------------------------------------------------------
        IF @insert_count > 0
            SET @logmessage = CONCAT(
                N'Auto job runner - insert completed. rowcount: ',
                @insert_count
            );
        ELSE
            SET @logmessage = CONCAT(
                N'Auto job runner - no activated job to be scheduled',
                ''
            );
           
         EXEC srp.audit_insertlog
                @loglevel = @level_info,
                @procname = @proc,
                @message  = @logmessage;

        ------------------------------------------------------------
        -- Update template status
        ------------------------------------------------------------
        IF @insert_count > 0
        BEGIN
            UPDATE jt
            SET
                jt.status              = N'triggered',
                jt.datetimelastupdated = SYSDATETIME()
            FROM srp.agentjobtemplate jt
            JOIN @triggeredjobs t
                ON t.agentjobtemplate_id = jt.id;

            SET @insert_count = @@ROWCOUNT;

            ------------------------------------------------------------
            -- Log update result
            ------------------------------------------------------------
            SET @logmessage = CONCAT(
                N'Auto job runner - template status updated to triggered. rowcount: ',
                @insert_count
            );

            EXEC srp.audit_insertlog
                @loglevel = @level_info,
                @procname = @proc,
                @message  = @logmessage;
        END;

        ------------------------------------------------------------
        -- Return result
        ------------------------------------------------------------
        SET @returnresult = N'Auto job completed';
        RETURN 0;

    END TRY
    BEGIN CATCH

        DECLARE @errormessage NVARCHAR(4000);

        SELECT @errormessage = CONCAT(
            'error_message: ', ERROR_MESSAGE(),
            ' | error_number=', ERROR_NUMBER(),
            ' | error_line=', ERROR_LINE(),
            ' | error_proc=', ISNULL(ERROR_PROCEDURE(), @proc),
            ' | xact_state=', XACT_STATE()
        );

        ------------------------------------------------------------
        -- CRITICAL FIX: prevent error 3930
        ------------------------------------------------------------
        IF XACT_STATE() <> 0
            ROLLBACK;

        EXEC srp.audit_insertlog
            @loglevel = @level_error,
            @procname = @proc,
            @message  = @errormessage;

        SET @returnresult = @errormessage;
        RETURN -1;
    END CATCH
END;

GO
