USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [esp].[crawlprojectjob_transaction](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[projectid] [bigint] NOT NULL,
	[foreign_index_id] [bigint] NULL,
	[datetimecreated] [datetime2](7) NULL,
	[status] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[crawlprojectjob_id] [bigint] NULL,
 CONSTRAINT [PK_crawlprojectjob_transaction] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [esp].[crawlprojectjob_transaction] ADD  CONSTRAINT [DF_crawlprojectjob_transaction_datetimecreated]  DEFAULT (sysdatetime()) FOR [datetimecreated]
GO
