-- Single query
-- Executed DbCommand (83ms) [Parameters=[@__p_0='?' (DbType = Int32)], CommandType='Text', CommandTimeout='30']
      SELECT [t].[Speciality], [t].[Id], [r0].[Name], [r0].[Id], [r1].[Position], [r1].[Id]
      FROM (
          SELECT TOP(@__p_0) [r].[Speciality], [r].[Id]
          FROM [Resume] AS [r]
          ORDER BY [r].[Id]
      ) AS [t]
      LEFT JOIN [ResumeEducation] AS [r0] ON [t].[Id] = [r0].[ResumeId]
      LEFT JOIN [ResumeExperience] AS [r1] ON [t].[Id] = [r1].[ResumeId]
      ORDER BY [t].[Id], [r0].[Id]

-- Split query
      -- Executed DbCommand (130ms) [Parameters=[@__p_0='?' (DbType = Int32)], CommandType='Text', CommandTimeout='30']
      SELECT TOP(@__p_0) [r].[Speciality], [r].[Id]
      FROM [Resume] AS [r]
      ORDER BY [r].[Id]

      -- Executed DbCommand (72ms) [Parameters=[@__p_0='?' (DbType = Int32)], CommandType='Text', CommandTimeout='30']
      SELECT [r0].[Name], [t].[Id]
      FROM (
          SELECT TOP(@__p_0) [r].[Id]
          FROM [Resume] AS [r]
          ORDER BY [r].[Id]
      ) AS [t]
      INNER JOIN [ResumeEducation] AS [r0] ON [t].[Id] = [r0].[ResumeId]
      ORDER BY [t].[Id]

      -- Executed DbCommand (105ms) [Parameters=[@__p_0='?' (DbType = Int32)], CommandType='Text', CommandTimeout='30']
      SELECT [r0].[Position], [t].[Id]
      FROM (
          SELECT TOP(@__p_0) [r].[Id]
          FROM [Resume] AS [r]
          ORDER BY [r].[Id]
      ) AS [t]
      INNER JOIN [ResumeExperience] AS [r0] ON [t].[Id] = [r0].[ResumeId]
      ORDER BY [t].[Id]
