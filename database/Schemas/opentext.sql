USE [ESPCustomApplication]
GO

IF SCHEMA_ID(N'opentext') IS NULL
    EXEC(N'CREATE SCHEMA [opentext] AUTHORIZATION [dbo]');
GO
