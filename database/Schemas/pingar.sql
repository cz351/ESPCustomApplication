USE [ESPCustomApplication]
GO

IF SCHEMA_ID(N'pingar') IS NULL
    EXEC(N'CREATE SCHEMA [pingar] AUTHORIZATION [dbo]');
GO
