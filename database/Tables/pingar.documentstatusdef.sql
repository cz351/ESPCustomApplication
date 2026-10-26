USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [pingar].[documentstatusdef](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[project_job_stepid] [int] NOT NULL,
	[project_crawleditem_status_id] [int] NOT NULL,
	[status] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[final] [bit] NULL,
	[datetimecreated] [datetime2](7) NOT NULL,
	[datetimelastupdated] [datetime2](7) NULL,
 CONSTRAINT [PK_documentstatusdef] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [pingar].[documentstatusdef] ADD  CONSTRAINT [DF_documentstatusdef_datetimecreated]  DEFAULT (sysdatetime()) FOR [datetimecreated]
GO
