USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [esp].[projectjob_transactiondetail](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[projectid] [bigint] NOT NULL,
	[project_crawleditem_id] [bigint] NULL,
	[otdataid] [bigint] NULL,
	[properties] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[project_crawleditem_status_id] [int] NULL,
	[status] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[pingardatetimecreated] [datetime2](7) NULL,
	[datetimecreated] [datetime2](7) NULL,
	[sourcelocation] [nvarchar](850) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[extractedfilelength] [bigint] NULL,
	[extractedtextlength] [bigint] NULL,
	[otdataname] [nvarchar](2000) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[otparentid] [bigint] NULL,
	[correlation_id] [uniqueidentifier] NULL,
	[agentjob_id_recrawl] [bigint] NULL,
 CONSTRAINT [PK_projectjob_transactiondetail] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]

GO
CREATE NONCLUSTERED INDEX [IX_projectjob_transactiondetail_recrawl] ON [esp].[projectjob_transactiondetail]
(
	[projectid] ASC,
	[agentjob_id_recrawl] ASC,
	[otdataid] ASC,
	[id] DESC
)
INCLUDE([status],[sourcelocation],[extractedfilelength],[extractedtextlength],[otdataname],[otparentid]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_projectjob_transactiondetail_recrawl_NULL] ON [esp].[projectjob_transactiondetail]
(
	[projectid] ASC,
	[otdataid] ASC,
	[id] DESC
)
INCLUDE([status],[sourcelocation],[extractedfilelength],[extractedtextlength],[otdataname],[otparentid]) 
WHERE ([agentjob_id_recrawl] IS NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
ALTER TABLE [esp].[projectjob_transactiondetail] ADD  CONSTRAINT [DF_projectjob_transdetail_datetimecreated]  DEFAULT (getdate()) FOR [datetimecreated]
GO
EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'link to Pingar-Workspace-Project-id column' , @level0type=N'SCHEMA',@level0name=N'esp', @level1type=N'TABLE',@level1name=N'projectjob_transactiondetail', @level2type=N'COLUMN',@level2name=N'projectid'
GO
