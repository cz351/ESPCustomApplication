USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
/*
Parameters:
@loglevel
    0 = OFF
    1 = ERROR
    2 = WARN
    3 = INFO
    4 = DEBUG
    5 = TRACE

Notes: matching same as [SRPCustomApplication].[srp].[audit_insertlog]
*/

CREATE PROCEDURE [srp].[audit_insertlog]
(
    @loglevel       INT,  
    @procname       SYSNAME,    
    @message        NVARCHAR(4000) = NULL
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE
        @userid         NVARCHAR(50),
        @correlation_id  UNIQUEIDENTIFIER,
        @loglevel_current   INT;

    SELECT @loglevel_current = ISNULL([value], 1) FROM [srp].[configuration] WHERE [key] = 'CFG_SRP_SQL_LogLevel';

    SET @userid =COALESCE(CAST(SESSION_CONTEXT(N'UserId') AS NVARCHAR(50)),ORIGINAL_LOGIN());
    SET @loglevel = COALESCE(@loglevel, CAST(SESSION_CONTEXT(N'loglevel') AS NVARCHAR(20)));
    SET @correlation_id = COALESCE(@correlation_id, TRY_CAST(SESSION_CONTEXT(N'correlationid') AS UNIQUEIDENTIFIER));

    IF @loglevel <= @loglevel_current BEGIN

        INSERT INTO [srp].[auditlog]
        (
            loglevel,
            modulename,
            userid,
            message,
            correlation_id
        )
        VALUES
        (
            @loglevel,
            @procname,
            @userid,
            @message,
            @correlation_id
        );

        RETURN SCOPE_IDENTITY();
    END

    RETURN 0;
END;

GO
