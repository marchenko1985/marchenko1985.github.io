// Read one Elasticsearch group_by=none Tasks API response per line.
import { createInterface } from 'node:readline'

function shape(x: unknown): unknown {
  if (x === null) return null
  if (Array.isArray(x)) {
    const items = x.map(v => JSON.stringify(shape(v)))
    return [...new Set(items)].sort().map(s => JSON.parse(s))
  }
  if (typeof x === 'object') {
    return Object.fromEntries(Object.entries(x).sort(([a], [b]) => a.localeCompare(b))
      .map(([k, v]) => [k, shape(v)]))
  }
  return typeof x
}

type Group = { indices: string, query: string, sightings: number,
               ids: Set<string>, maxAgeMs: number }
const groups = new Map<string, Group>()
let snapshots = 0, skipped = 0
for await (const line of createInterface({ input: process.stdin })) {
  if (!line.trim()) continue
  const response = JSON.parse(line)
  if (!Array.isArray(response.tasks) || response.node_failures?.length ||
      response.task_failures?.length) throw new Error('Missing or incomplete task list')
  snapshots++
  for (const task of response.tasks) {
    const match = /indices\[([^\]]*)\].*?, source\[(.*)\]$/s.exec(task.description ?? '')
    if (!match || !Number.isFinite(task.running_time_in_nanos)) { skipped++; continue }
    let query: string
    try { query = JSON.stringify(shape(JSON.parse(match[2]))) }
    catch { skipped++; continue }
    const names = match[1].split(',').map(s => s.trim().replace(/\d+/g, '0'))
    const indices = [...new Set(names)].sort().join(',')
    const key = JSON.stringify([indices, query])
    const group = groups.get(key) ?? { indices, query, sightings: 0,
      ids: new Set<string>(), maxAgeMs: 0 }
    group.sightings++
    group.ids.add(JSON.stringify([task.node, task.id, task.start_time_in_millis]))
    group.maxAgeMs = Math.max(group.maxAgeMs, task.running_time_in_nanos / 1e6)
    groups.set(key, group)
  }
}
const rows = [...groups.values()].sort((a,b) => b.sightings - a.sightings)
console.log(JSON.stringify({ snapshots, skipped, rows: rows.map(({ ids, ...row }) =>
  ({ ...row, distinctTasks: ids.size })) }, null, 2))
