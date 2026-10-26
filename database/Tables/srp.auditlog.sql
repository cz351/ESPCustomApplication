USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [srp].[auditlog](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[modulename] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[loglevel] [int] NULL,
	[userid] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[message] [nvarchar](4000) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[correlation_id] [uniqueidentifier] NULL,
	[datetimecreated] [datetime2](7) NULL,
 CONSTRAINT [PK_errorlog] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]

GO
CREATE NONCLUSTERED INDEX [IX_auditlog_correlation_id] ON [srp].[auditlog]
(
	[correlation_id] ASC
)
INCLUDE([loglevel],[modulename],[userid],[id]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_auditlog_loglevel_id] ON [srp].[auditlog]
(
	[loglevel] ASC,
	[id] DESC
)
INCLUDE([modulename],[correlation_id]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
ALTER TABLE [srp].[auditlog] ADD  CONSTRAINT [DF_errorlog_datetimecreated]  DEFAULT (sysdatetime()) FOR [datetimecreated]
GO
