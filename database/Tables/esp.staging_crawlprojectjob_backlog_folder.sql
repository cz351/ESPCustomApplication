USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [esp].[staging_crawlprojectjob_backlog_folder](
	[folderid] [bigint] NOT NULL,
	[folderpath] [nvarchar](max) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
	[crawlprojectjob_id] [bigint] NOT NULL,
	[session_id] [int] NOT NULL,
 CONSTRAINT [PK__staging___C20BC20BA6B8017D] PRIMARY KEY CLUSTERED 
(
	[folderid] ASC,
	[crawlprojectjob_id] ASC,
	[session_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]

GO
