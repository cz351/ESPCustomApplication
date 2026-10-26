USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE PROCEDURE [srp].[trans_insertlog]
(
    @procname       SYSNAME,
    @data  NVARCHAR(MAX)
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE
        @userid         NVARCHAR(50),
        @correlation_id  UNIQUEIDENTIFIER;

    SET @userid =COALESCE(CAST(SESSION_CONTEXT(N'UserId') AS NVARCHAR(50)),ORIGINAL_LOGIN());
    SET @correlation_id = COALESCE(@correlation_id, TRY_CAST(SESSION_CONTEXT(N'correlationid') AS UNIQUEIDENTIFIER));

    INSERT INTO [srp].[translog]
         (
            [data]
           ,[userid]
           ,[correlation_id]
           ,[modulename]
        )
    VALUES
    (
        @data,
        @userid,
        @correlation_id,
        @procname
    );

    RETURN SCOPE_IDENTITY();
END;

GO
