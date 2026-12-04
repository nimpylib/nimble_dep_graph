import std/[strformat, strutils, tables]
import ./[defaults, parserepo]

type
  Edge* = object
    src*, dst*: string
    version*: string
    sourceFile*: string

  Graph* = object
    nodes*: seq[string]
    nodeSet: Table[string, bool]
    edges*: seq[Edge]
    edgeIndex: Table[(string, string), int]

  NodeStyle* = object
    ## DOT attributes used for a node. Both Graphviz and vis-network's DOT
    ## parser understand the color/font attributes; `shape` is passed through
    ## to vis-network as well.
    shape*: string
    style*: string
    color*: string
    fillColor*: string
    fontColor*: string

  GraphStyle* = object
    ## Change these in code to use a different visual style.
    published*: NodeStyle
    unpublished*: NodeStyle

const
  DefaultNodeStyle* = NodeStyle()
  DefaultPublishedNodeStyle* = NodeStyle(
    shape: "box",
    style: "filled,rounded",
    color: "#4f7cac",
    fillColor: "#e6f0fa",
    fontColor: "#1f3b57",
  )
  DefaultGraphStyle* = GraphStyle(
    published: DefaultPublishedNodeStyle,
    unpublished: DefaultNodeStyle,
  )

proc initGraph*(): Graph =
  Graph(nodes: @[], nodeSet: initTable[string, bool](), edges: @[], edgeIndex: initTable[(string, string), int]())

proc addNode*(graph: var Graph, repo: string) =
  if not graph.nodeSet.hasKey(repo):
    graph.nodeSet[repo] = true
    graph.nodes.add(repo)

proc addEdge*(graph: var Graph, edge: Edge) =
  let key = (edge.src, edge.dst)
  if graph.edgeIndex.hasKey(key):
    let idx = graph.edgeIndex[key]
    graph.edges[idx] = edge
  else:
    graph.edgeIndex[key] = graph.edges.len
    graph.edges.add(edge)


proc simplify(repo: string): string =
  if repo.startsWith(DefOrg):
    return repo[DefOrg.len .. ^1]
  repo

proc toMermaid*(graph: Graph): string =
  var lines = @["graph TD"]
  if graph.edges.len == 0:
    for node in graph.nodes:
      lines.add("  " & simplify(node))
  else:
    for edge in graph.edges:
      lines.add(&"  {simplify(edge.src)} --> {simplify(edge.dst)}")
  lines.join("\n") & '\n'

proc escapeDot(s: string): string =
  s.multiReplace(
    ("\\", "\\\\"),
    ("\"", "\\\""),
  ).simplify

proc toDotAttrs(style: NodeStyle): string =
  var attrs: seq[string]
  template addAttr(name, value: string) =
    if value.len > 0:
      attrs.add(name & "=\"" & value & "\"")
  addAttr("shape", style.shape)
  addAttr("style", style.style)
  addAttr("color", style.color)
  addAttr("fillcolor", style.fillColor)
  addAttr("fontcolor", style.fontColor)
  attrs.join(", ")

proc toDot*(graph: Graph, style: GraphStyle = DefaultGraphStyle): string =
  var lines = @["digraph deps {", "  rankdir=LR;"]
  for node in graph.nodes:
    let attrs = toDotAttrs(
      if node.isPublishedRepo: style.published else: style.unpublished
    )
    if attrs.len > 0:
      lines.add(&"  \"{escapeDot(node)}\" [{attrs}];")
    else:
      lines.add(&"  \"{escapeDot(node)}\";")

  for edge in graph.edges:
    if edge.version.len > 0:
      lines.add(&"  \"{escapeDot(edge.src)}\" -> \"{escapeDot(edge.dst)}\" [label=\"{escapeDot(edge.version)}\"];")
    else:
      lines.add(&"  \"{escapeDot(edge.src)}\" -> \"{escapeDot(edge.dst)}\";")

  lines.add("}")
  lines.join("\n") & "\n"
