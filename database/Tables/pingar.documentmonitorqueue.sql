USE [ESPCustomApplication]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [pingar].[documentmonitorqueue](
	[id] [bigint] NOT NULL,
	[projectid] [bigint] NOT NULL,
	[project_crawleditem_id] [bigint] NOT NULL,
	[otdataid] [bigint] NOT NULL,
	[datetimecreated] [datetime2](7) NOT NULL,
	[status] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[foreign_id] [bigint] NOT NULL,
	[foreign_table] [nvarchar](100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
	[datetimelastupdated] [datetime] NULL,
 CONSTRAINT [PK_documentmonitorqueue] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]

GO
