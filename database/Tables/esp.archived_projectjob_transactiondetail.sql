USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [esp].[archived_projectjob_transactiondetail](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[projectjob_transactiondetail_id] [bigint] NULL,
	[projectid] [bigint] NOT NULL,
	[project_crawleditem_id] [bigint] NULL,
	[otdataid] [bigint] NULL,
	[properties] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[project_crawleditem_status_id] [int] NULL,
	[status] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[pingardatetimecreated] [datetime2](7) NULL,
	[projectjob_transactiondetail_datetimecreated] [datetime2](7) NULL,
	[datetimecreated] [datetime2](7) NULL,
	[sourcelocation] [nvarchar](850) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[extractedfilelength] [bigint] NULL,
	[extractedtextlength] [bigint] NULL,
	[otdataname] [nvarchar](2000) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[otparentid] [bigint] NULL,
 CONSTRAINT [PK_history_projectjob_transactiondetail] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]

GO
ALTER TABLE [esp].[archived_projectjob_transactiondetail] ADD  CONSTRAINT [DF_history_projectjob_transdetail_datetimecreated]  DEFAULT (getdate()) FOR [datetimecreated]
GO
