USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [esp].[crawlprojectjob_transactiondetail](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[crawlprojectjob_id] [bigint] NOT NULL,
	[projectid] [bigint] NOT NULL,
	[sourcelocation] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[foreign_index_id] [bigint] NULL,
	[otdataid] [bigint] NOT NULL,
	[otdatetimelastupdated] [datetime2](7) NULL,
	[properties] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[datetimecreated] [datetime2](7) NULL,
	[datetimecontentdownloaded] [datetime] NULL,
	[datetimemetadatadownloaded] [datetime] NULL,
	[datetimetextextracted] [datetime] NULL,
	[textlength] [bigint] NULL,
	[filelength] [bigint] NULL,
	[project_crawleditem_id] [bigint] NULL,
	[contentextractionstatus] [nvarchar](250) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[status] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[foreign_index_tablename] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[agentjob_id_recrawl] [bigint] NULL,
 CONSTRAINT [PK_crawlprojectjob_transactiondetail_id] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]

GO
CREATE NONCLUSTERED INDEX [IX_cjtd_projectid_id] ON [esp].[crawlprojectjob_transactiondetail]
(
	[projectid] ASC,
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
CREATE NONCLUSTERED INDEX [IX_cpjtd_recrawl_failed] ON [esp].[crawlprojectjob_transactiondetail]
(
	[projectid] ASC,
	[agentjob_id_recrawl] ASC,
	[status] ASC,
	[otdataid] ASC,
	[id] DESC
)
INCLUDE([foreign_index_id],[foreign_index_tablename],[crawlprojectjob_id],[sourcelocation],[filelength],[textlength],[properties]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_crawlprojectjob_id_foreign_index_id] ON [esp].[crawlprojectjob_transactiondetail]
(
	[crawlprojectjob_id] ASC,
	[foreign_index_id] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_crawlprojectjobtransactiondetail_otdataid] ON [esp].[crawlprojectjob_transactiondetail]
(
	[otdataid] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
