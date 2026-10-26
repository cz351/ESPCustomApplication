USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [pingar].[project_transactiondetail](
	[id] [bigint] NOT NULL,
	[project_job_stepid] [int] NOT NULL,
	[project_crawleditem_status_id] [int] NOT NULL,
	[statusid] [int] NOT NULL,
	[projectid] [bigint] NOT NULL,
	[project_crawleditem_id] [bigint] NOT NULL,
	[otdataid] [bigint] NOT NULL,
	[datetimecreated] [datetime2](7) NOT NULL,
	[pingardatetimecreated] [datetime2](7) NULL,
	[sourcelocation] [nvarchar](850) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[correlation_id] [uniqueidentifier] NULL,
	[datetimeindexed_fusion] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_project_transactiondetail] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]

GO
