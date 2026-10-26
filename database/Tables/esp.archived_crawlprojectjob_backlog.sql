USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [esp].[archived_crawlprojectjob_backlog](
	[sourcelocation] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[otdataid] [bigint] NULL,
	[otsubtype] [int] NULL,
	[otdataname] [nvarchar](300) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[otversion] [int] NULL,
	[otancestor] [nvarchar](2000) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[otfilelength] [bigint] NULL,
	[otdatetimecreated] [datetime] NULL,
	[crawlprojectjob_backlog_datetimecreated] [datetime2](7) NULL,
	[parentid] [bigint] NULL,
	[crawlprojectjob_backlog_id] [bigint] NULL,
	[datetimecreated] [datetime2](7) NULL,
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[nature] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
 CONSTRAINT [PK_history_crawlprojectjob_backlog] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]

GO
SET ANSI_PADDING ON

GO
CREATE NONCLUSTERED INDEX [IX_archived_backlog_sourcelocation] ON [esp].[archived_crawlprojectjob_backlog]
(
	[sourcelocation] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
ALTER TABLE [esp].[archived_crawlprojectjob_backlog] ADD  CONSTRAINT [DF_history_crawlprojectjob_backlog_datetimecreated]  DEFAULT (sysdatetime()) FOR [datetimecreated]
GO
