USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE   FUNCTION [srp].[fn_validate_exec_script]
(
    @script NVARCHAR(MAX)
)
RETURNS BIT
AS
BEGIN
    IF (
        @script LIKE '%DROP %' OR
        @script LIKE '%ALTER %' OR
        @script LIKE '%TRUNCATE %' OR
        @script LIKE '%xp[_]%' OR
        @script LIKE '%sp[_]OA%' OR
        @script LIKE '%OPENROWSET%' OR
        @script LIKE '%EXEC(%' OR
        @script LIKE '%--%' OR
        @script LIKE '%/*%'
    )
        RETURN 0;

    RETURN 1;
END;

GO
