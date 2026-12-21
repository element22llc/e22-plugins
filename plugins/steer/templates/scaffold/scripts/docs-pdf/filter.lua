-- steer - pandoc filter for scripts/docs-pdf.sh: resolves each source file's links and
-- images against that file, and renders Mermaid blocks to SVG with merman-cli.
local work = os.getenv("STEER_PDF_WORK")
local font = os.getenv("STEER_PDF_FONT")
local merman_config = os.getenv("STEER_PDF_MERMAN_CONFIG")

local function warn(msg)
  io.stderr:write("docs-pdf: " .. msg .. "\n")
end

local function dirname(path)
  return path:match("^(.*)/[^/]*$") or ""
end

-- A path relative to the repo root, or nil when it climbs above it.
local function resolve(base, target)
  local parts = {}
  local full = base == "" and target or base .. "/" .. target
  for seg in full:gmatch("[^/]+") do
    if seg == ".." then
      if #parts == 0 then
        return nil
      end
      table.remove(parts)
    elseif seg ~= "." then
      table.insert(parts, seg)
    end
  end
  return table.concat(parts, "/")
end

local function has_scheme(target)
  return target:match("^%a[%w+.-]*:") ~= nil
end

-- GitHub's heading anchor, so a link written for GitHub lands on the same heading.
local function github_slug(text)
  local s = text:lower():gsub("[^%w%- _]", ""):gsub(" ", "-")
  return s
end

local function file_key(path)
  local s = path:lower():gsub("[^%w]+", "-")
  return s
end

local diagrams = 0

local function render_mermaid(block)
  diagrams = diagrams + 1
  local out = string.format("%s/diagram-%d.svg", work, diagrams)
  pandoc.pipe("merman-cli", {
    "render", "-", "--format", "svg", "--svg-pipeline", "resvg-safe", "--svg-outlines",
    "--font-file", font, "--config-file", merman_config, "--quiet", "--output", out,
  }, block.text)
  local attrs = {}
  local f = io.open(out, "r")
  local svg = f and f:read("a") or ""
  if f then
    f:close()
  end
  local width = tonumber(svg:match('<svg[^>]-%swidth="([%d.]+)'))
  if width == nil or width > 450 then
    attrs.width = "100%"
  end
  return pandoc.Para({ pandoc.Image({}, out, "", attrs) })
end

function Pandoc(doc)
  local first_heading = {}
  local order = {}
  local ids = {}

  for _, div in ipairs(doc.blocks) do
    if div.t == "Div" and div.classes:includes("steer-source") then
      local src = div.attributes.source
      local key = file_key(src)
      div.content = div.content:walk({
        Header = function(h)
          h.identifier = key .. "--" .. github_slug(pandoc.utils.stringify(h.content))
          ids[h.identifier] = true
          if first_heading[src] == nil then
            first_heading[src] = h.identifier
            table.insert(order, src)
          end
          return h
        end,
      })
    end
  end

  local function link_target(src, target)
    local path, frag = target:match("^([^#]*)#?(.*)$")
    local dest = src
    if path ~= "" then
      dest = resolve(dirname(src), path)
    end
    if dest == nil then
      return nil
    end
    if first_heading[dest] == nil then
      -- A folder link lands on the folder's first file in the PDF.
      for _, path in ipairs(order) do
        if path:sub(1, #dest + 1) == dest .. "/" then
          return "#" .. first_heading[path]
        end
      end
      return nil
    end
    if frag ~= "" and ids[file_key(dest) .. "--" .. frag] then
      return "#" .. file_key(dest) .. "--" .. frag
    end
    return "#" .. first_heading[dest]
  end

  for _, div in ipairs(doc.blocks) do
    if div.t == "Div" and div.classes:includes("steer-source") then
      local src = div.attributes.source
      div.content = div.content:walk({
        Link = function(link)
          if has_scheme(link.target) then
            return link
          end
          local target = link_target(src, link.target)
          if target == nil then
            warn(src .. ": " .. link.target .. " is not in the PDF; kept as text")
            return link.content
          end
          link.target = target
          return link
        end,
        Image = function(img)
          if has_scheme(img.src) then
            warn(src .. ": remote image " .. img.src .. " cannot be embedded; kept as its caption")
            return img.caption
          end
          img.src = resolve(dirname(src), img.src) or img.src
          return img
        end,
        CodeBlock = function(block)
          if block.classes:includes("mermaid") then
            return render_mermaid(block)
          end
        end,
      })
    end
  end
  return doc
end
