-- VeltroxUI / Core / Gif
-- Pure Luau GIF decoder (GIF87a/89a: global/local palettes, transparency, interlace, disposal 0-3)
-- plus a minimal PNG writer, used to play animated GIFs where Roblox cannot.
-- Frames are composited straight at the output size (nearest neighbour) to keep it cheap,
-- and the decoder yields on a time budget so the game keeps running smoothly.

local Gif = {}

local readu8, writeu8 = buffer.readu8, buffer.writeu8
local readu16, writeu16 = buffer.readu16, buffer.writeu16
local writeu32 = buffer.writeu32
local band, bor, bxor = bit32.band, bit32.bor, bit32.bxor
local lshift, rshift = bit32.lshift, bit32.rshift

function Gif.IsGif(data)
	return type(data) == "string" and data:sub(1, 4) == "GIF8"
end

local function skipBlocks(buf, pos, size)
	while pos < size do
		local len = readu8(buf, pos)
		pos = pos + 1
		if len == 0 then break end
		pos = pos + len
	end
	return pos
end

-- palette as 1-based array of packed little-endian RGBA u32 values
local function readPalette(buf, pos, count)
	local pal = table.create(256, 0xFF000000)
	for i = 1, count do
		local o = pos + (i - 1) * 3
		pal[i] = readu8(buf, o) + readu8(buf, o + 1) * 256 + readu8(buf, o + 2) * 65536 + 0xFF000000
	end
	return pal
end

-- Walk the file once: frame offsets, delays, disposal and transparency.
local function scan(buf, size)
	if size < 13 or buffer.readstring(buf, 0, 4) ~= "GIF8" then return nil, "not a GIF" end
	local info = { Width = readu16(buf, 6), Height = readu16(buf, 8), Frames = {} }
	local packed = readu8(buf, 10)
	local pos = 13
	if band(packed, 0x80) ~= 0 then
		local n = lshift(1, band(packed, 7) + 1)
		info.Palette = readPalette(buf, pos, n)
		pos = pos + n * 3
	end
	local gce = nil
	while pos < size do
		local b = readu8(buf, pos)
		if b == 0x21 then
			local label = readu8(buf, pos + 1)
			if label == 0xF9 and pos + 7 < size then
				local p = readu8(buf, pos + 3)
				gce = {
					Disposal = band(rshift(p, 2), 7),
					Transparent = band(p, 1) ~= 0 and readu8(buf, pos + 6) or nil,
					Delay = readu16(buf, pos + 4),
				}
			end
			pos = skipBlocks(buf, pos + 2, size)
		elseif b == 0x2C then
			if pos + 10 > size then break end
			local frame = {
				Offset = pos,
				Delay = gce and gce.Delay or 0,
				Disposal = gce and gce.Disposal or 0,
				Transparent = gce and gce.Transparent or nil,
			}
			local fp = readu8(buf, pos + 9)
			local p = pos + 10
			if band(fp, 0x80) ~= 0 then p = p + lshift(1, band(fp, 7) + 1) * 3 end
			p = p + 1 -- LZW minimum code size
			pos = skipBlocks(buf, p, size)
			table.insert(info.Frames, frame)
			gce = nil
		elseif b == 0x3B then
			break
		else
			break -- unknown block: stop at what we have
		end
	end
	if #info.Frames == 0 then return nil, "GIF has no frames" end
	return info
end
Gif.Scan = function(data)
	local buf = buffer.fromstring(data)
	return scan(buf, buffer.len(buf))
end

-- shared work buffers
local prefix = buffer.create(4096 * 2)
local suffix = buffer.create(4096)
local stack = buffer.create(4097)

-- LZW decode `srcLen` bytes of `src` into `out` (palette indices). Returns pixels written.
local function lzw(src, srcLen, minCode, out, npix, yield)
	if minCode < 2 or minCode > 11 then return 0 end
	local clear = lshift(1, minCode)
	local eoi = clear + 1
	local codeSize = minCode + 1
	local codeMask = lshift(1, codeSize) - 1
	local nextCode = eoi + 1
	local prev = -1
	local first = 0
	local bits, nbits, ip, op = 0, 0, 0, 0
	local check = 16384
	for i = 0, clear - 1 do writeu8(suffix, i, i) end
	while op < npix do
		while nbits < codeSize do
			if ip >= srcLen then return op end
			bits = bits + lshift(readu8(src, ip), nbits)
			ip = ip + 1
			nbits = nbits + 8
		end
		local code = band(bits, codeMask)
		bits = rshift(bits, codeSize)
		nbits = nbits - codeSize
		if code == clear then
			codeSize = minCode + 1
			codeMask = lshift(1, codeSize) - 1
			nextCode = eoi + 1
			prev = -1
		elseif code == eoi then
			break
		elseif prev == -1 then
			if code >= clear then return op end
			writeu8(out, op, code)
			op = op + 1
			first = code
			prev = code
		else
			if code > nextCode then return op end -- corrupt stream
			local inCode = code
			local sp = 0
			if code == nextCode then
				writeu8(stack, 0, first)
				sp = 1
				code = prev
			end
			while code >= clear do
				if sp >= 4096 then return op end
				writeu8(stack, sp, readu8(suffix, code))
				sp = sp + 1
				code = readu16(prefix, code * 2)
			end
			first = code
			writeu8(stack, sp, first)
			sp = sp + 1
			if op + sp > npix then sp = sp - (op + sp - npix) end
			while sp > 0 do
				sp = sp - 1
				writeu8(out, op, readu8(stack, sp))
				op = op + 1
			end
			if nextCode < 4096 then
				writeu16(prefix, nextCode * 2, prev)
				writeu8(suffix, nextCode, first)
				nextCode = nextCode + 1
				if nextCode > codeMask and codeSize < 12 then
					codeSize = codeSize + 1
					codeMask = lshift(1, codeSize) - 1
				end
			end
			prev = inCode
		end
		if op >= check then
			check = op + 16384
			yield()
		end
	end
	return op
end

-- Decode(data, opts, onFrame) -> info | nil, err
--   opts.MaxSize   longest output side in pixels (default 400)
--   opts.MaxFrames frames kept; extra frames are merged into the kept ones (default 100)
--   opts.Budget    seconds of work per game frame before yielding (default 0.006)
--   onFrame(canvas, width, height, delaySeconds, index, count): canvas is RGBA, reused, copy it
function Gif.Decode(data, opts, onFrame)
	opts = opts or {}
	local buf = buffer.fromstring(data)
	local size = buffer.len(buf)
	local info, err = scan(buf, size)
	if not info then return nil, err end

	local W, H = info.Width, info.Height
	if W < 1 or H < 1 then return nil, "bad GIF size" end
	local maxSize = math.max(tonumber(opts.MaxSize) or 400, 16)
	local scale = math.min(1, maxSize / math.max(W, H))
	local ow, oh = math.max(1, math.floor(W * scale + 0.5)), math.max(1, math.floor(H * scale + 0.5))
	info.OutWidth, info.OutHeight = ow, oh

	-- which frames to keep and how long each one stays up
	local total = #info.Frames
	local maxFrames = math.max(tonumber(opts.MaxFrames) or 100, 1)
	local step = math.max(1, math.ceil(total / maxFrames))
	local kept, delays = {}, {}
	for i = 1, total, step do
		local d = 0
		for j = i, math.min(i + step - 1, total) do
			local fd = info.Frames[j].Delay
			d = d + ((fd and fd >= 2) and fd or 10) -- browsers treat 0-1 as 10 (100 ms)
		end
		kept[i] = #delays + 1
		table.insert(delays, d / 100)
	end
	info.Delays = delays
	info.Count = #delays

	-- output -> source pixel maps
	local srcX, srcY = table.create(ow, 0), table.create(oh, 0)
	for x = 0, ow - 1 do srcX[x + 1] = math.min(W - 1, math.floor((x + 0.5) * W / ow)) end
	for y = 0, oh - 1 do srcY[y + 1] = math.min(H - 1, math.floor((y + 0.5) * H / oh)) end

	local canvas = buffer.create(ow * oh * 4)
	local saved = nil
	local indices = buffer.create(math.max(W * H, 1))
	local lzwData = buffer.create(65536)

	local budget = tonumber(opts.Budget) or 0.006
	local sliceStart = os.clock()
	local function yield()
		if os.clock() - sliceStart > budget then
			task.wait()
			sliceStart = os.clock()
		end
	end

	local function outRange(f0, f1, map, n)
		-- first/last output coordinate whose source lies in [f0, f1)
		local a, b = nil, nil
		for i = 1, n do
			local s = map[i]
			if s >= f0 and s < f1 then
				if not a then a = i end
				b = i
			elseif a then
				break
			end
		end
		return a, b
	end

	local function clearRect(fx, fy, fw, fh)
		local x0, x1 = outRange(fx, fx + fw, srcX, ow)
		local y0, y1 = outRange(fy, fy + fh, srcY, oh)
		if not x0 or not y0 then return end
		for oy = y0, y1 do
			buffer.fill(canvas, ((oy - 1) * ow + (x0 - 1)) * 4, 0, (x1 - x0 + 1) * 4)
		end
	end

	local prevFrame = nil
	for i, frame in ipairs(info.Frames) do
		-- dispose the previous frame
		if prevFrame then
			if prevFrame.Disposal == 2 then
				clearRect(prevFrame.X, prevFrame.Y, prevFrame.W, prevFrame.H)
			elseif prevFrame.Disposal == 3 and saved then
				buffer.copy(canvas, 0, saved)
			end
		end

		local pos = frame.Offset
		local fx, fy = readu16(buf, pos + 1), readu16(buf, pos + 3)
		local fw, fh = readu16(buf, pos + 5), readu16(buf, pos + 7)
		local fp = readu8(buf, pos + 9)
		frame.X, frame.Y, frame.W, frame.H = fx, fy, fw, fh
		pos = pos + 10
		local palette = info.Palette
		if band(fp, 0x80) ~= 0 then
			local n = lshift(1, band(fp, 7) + 1)
			palette = readPalette(buf, pos, n)
			pos = pos + n * 3
		end
		palette = palette or readPalette(buf, 0, 0)
		local interlaced = band(fp, 0x40) ~= 0
		local minCode = readu8(buf, pos)
		pos = pos + 1

		-- gather the data sub-blocks into one buffer
		local len, p = 0, pos
		while p < size do
			local l = readu8(buf, p)
			if l == 0 then break end
			len = len + l
			p = p + l + 1
		end
		if len > buffer.len(lzwData) then lzwData = buffer.create(len) end
		local w = 0
		p = pos
		while p < size do
			local l = readu8(buf, p)
			if l == 0 then break end
			buffer.copy(lzwData, w, buf, p + 1, math.min(l, size - p - 1))
			w = w + l
			p = p + l + 1
		end

		local npix = fw * fh
		if frame.Disposal == 3 then
			saved = saved or buffer.create(ow * oh * 4)
			buffer.copy(saved, 0, canvas)
		end

		if npix > 0 then
			if npix > buffer.len(indices) then indices = buffer.create(npix) end
			local got = lzw(lzwData, len, minCode, indices, npix, yield)
			local transparent = frame.Transparent
			if got < npix then buffer.fill(indices, got, transparent or 0, npix - got) end

			-- decoded row -> image row (interlace)
			local rowOf = nil
			if interlaced then
				rowOf = table.create(fh, 0)
				local r = 0
				for _, pass in ipairs({ { 0, 8 }, { 4, 8 }, { 2, 4 }, { 1, 2 } }) do
					for y = pass[1], fh - 1, pass[2] do
						rowOf[y + 1] = r
						r = r + 1
					end
				end
			end

			local x0, x1 = outRange(fx, fx + fw, srcX, ow)
			local y0, y1 = outRange(fy, fy + fh, srcY, oh)
			if x0 and y0 then
				local tIndex = transparent or -1
				for oy = y0, y1 do
					local row = srcY[oy] - fy
					if rowOf then row = rowOf[row + 1] end
					local base = row * fw - fx
					local out = ((oy - 1) * ow) * 4
					if oy % 32 == 0 then yield() end
					for ox = x0, x1 do
						local idx = readu8(indices, base + srcX[ox])
						if idx ~= tIndex then
							writeu32(canvas, out + (ox - 1) * 4, palette[idx + 1])
						end
					end
				end
			end
		end

		local k = kept[i]
		if k then onFrame(canvas, ow, oh, delays[k], k, info.Count) end
		prevFrame = frame
		yield()
	end
	return info
end

-- PNG writer (stored deflate: no compression, but tiny and fast) ----------------
local crcTable = table.create(256, 0)
for n = 0, 255 do
	local c = n
	for _ = 1, 8 do
		if band(c, 1) == 1 then c = bxor(0xEDB88320, rshift(c, 1)) else c = rshift(c, 1) end
	end
	crcTable[n + 1] = c
end

local function crc32(buf, off, len, yield)
	local c = 0xFFFFFFFF
	local i, last = off, off + len - 1
	while i <= last do
		local stop = math.min(last, i + 32767)
		for j = i, stop do
			c = bxor(crcTable[band(bxor(c, readu8(buf, j)), 255) + 1], rshift(c, 8))
		end
		i = stop + 1
		if yield then yield() end
	end
	return bxor(c, 0xFFFFFFFF)
end

local function be32(buf, off, v)
	writeu8(buf, off, band(rshift(v, 24), 255))
	writeu8(buf, off + 1, band(rshift(v, 16), 255))
	writeu8(buf, off + 2, band(rshift(v, 8), 255))
	writeu8(buf, off + 3, band(v, 255))
end

function Gif.EncodePNG(canvas, w, h, yield)
	local stride = w * 4 + 1
	local rawLen = stride * h
	local raw = buffer.create(rawLen)
	for y = 0, h - 1 do
		buffer.copy(raw, y * stride + 1, canvas, y * w * 4, w * 4)
	end
	-- adler32
	local a, b = 1, 0
	local i = 0
	while i < rawLen do
		local n = math.min(5552, rawLen - i)
		for j = i, i + n - 1 do
			a = a + readu8(raw, j)
			b = b + a
		end
		a = a % 65521
		b = b % 65521
		i = i + n
		if yield then yield() end
	end
	local blocks = math.max(1, math.ceil(rawLen / 65535))
	local zlen = 2 + rawLen + blocks * 5 + 4
	local total = 8 + 25 + (12 + zlen) + 12
	local out = buffer.create(total)
	buffer.writestring(out, 0, "\137PNG\r\n\26\n")
	-- IHDR
	be32(out, 8, 13)
	buffer.writestring(out, 12, "IHDR")
	be32(out, 16, w)
	be32(out, 20, h)
	writeu8(out, 24, 8) -- bit depth
	writeu8(out, 25, 6) -- RGBA
	writeu8(out, 26, 0)
	writeu8(out, 27, 0)
	writeu8(out, 28, 0)
	be32(out, 29, crc32(out, 12, 17))
	-- IDAT
	local p = 33
	be32(out, p, zlen)
	buffer.writestring(out, p + 4, "IDAT")
	local d = p + 8
	writeu8(out, d, 0x78)
	writeu8(out, d + 1, 0x01)
	d = d + 2
	local src = 0
	for blk = 1, blocks do
		local n = math.min(65535, rawLen - src)
		writeu8(out, d, blk == blocks and 1 or 0)
		writeu16(out, d + 1, n)
		writeu16(out, d + 3, bxor(n, 0xFFFF))
		buffer.copy(out, d + 5, raw, src, n)
		d = d + 5 + n
		src = src + n
	end
	be32(out, d, bor(lshift(b, 16), a))
	d = d + 4
	be32(out, d, crc32(out, p + 4, zlen + 4, yield))
	if yield then yield() end
	d = d + 4
	-- IEND
	be32(out, d, 0)
	buffer.writestring(out, d + 4, "IEND")
	be32(out, d + 8, crc32(out, d + 4, 4))
	return buffer.tostring(out)
end

return Gif
