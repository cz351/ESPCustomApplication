USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [esp].[archived_crawlprojectjob_transactiondetail](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[crawlprojectjob_transactiondetail_id] [bigint] NULL,
	[crawlprojectjob_id] [bigint] NULL,
	[projectid] [bigint] NULL,
	[sourcelocation] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[foreign_index_id] [bigint] NULL,
	[otdataid] [bigint] NULL,
	[datetimecreated] [datetime2](7) NULL,
	[datetimecontentdownloaded] [datetime] NULL,
	[datetimemetadatadownloaded] [datetime] NULL,
	[datetimetextextracted] [datetime] NULL,
	[textlength] [bigint] NULL,
	[filelength] [bigint] NULL,
	[project_crawleditem_id] [bigint] NULL,
	[contentextractionstatus] [nvarchar](250) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[status] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[crawlprojectjob_transactiondetail_datetimecreated] [datetime2](7) NULL,
	[remark] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[foreign_index_tablename] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[agentjob_id_recrawl] [bigint] NULL
) ON [PRIMARY]

GO
CREATE NONCLUSTERED INDEX [IX_archived_cjtd_projectid] ON [esp].[archived_crawlprojectjob_transactiondetail]
(
	[projectid] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
ALTER TABLE [esp].[archived_crawlprojectjob_transactiondetail] ADD  CONSTRAINT [DF_archived_crawlprojectjob_transactiondetail_datetimecreated]  DEFAULT (sysdatetime()) FOR [datetimecreated]
GO
