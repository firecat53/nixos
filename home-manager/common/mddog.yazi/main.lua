-- Copied from https://mddog.dev/docs/yazi (not packaged upstream)
local M = {}

local function macos_theme()
	if ya.target_os() ~= "macos" then
		return nil
	end
	local output = Command("defaults"):arg({ "read", "-g", "AppleInterfaceStyle" }):output()
	return output and output.stdout:match("^Dark") and "dark" or "light"
end

function M:peek(job)
	local cache = ya.file_cache(job)
	if not cache then
		return
	end
	local theme = macos_theme()
	cache = Url(string.format("%s-%dx%d-%d%s", tostring(cache), job.area.w, job.area.h, job.skip, theme and "-" .. theme or ""))
	if not fs.cha(cache) then
		local args = {
			"--render", tostring(cache),
			"--cols", tostring(job.area.w),
			"--rows", tostring(job.area.h),
			"--scroll", tostring(job.skip),
		}
		if theme then
			args[#args + 1] = "--theme"
			args[#args + 1] = theme
		end
		args[#args + 1] = tostring(job.file.path)
		local output, err = Command("mdd"):arg(args):output()
		if not output then
			return ya.preview_widget(job, Err("Failed to start `mdd`, error: %s", err))
		elseif not output.status.success then
			return ya.preview_widget(job, Err("mdd failed: %s", output.stderr))
		end
		local scroll = tonumber(output.stdout:match("^(%d+)"))
		if scroll and scroll < job.skip then
			fs.remove("file", cache)
			return ya.emit("peek", { scroll, only_if = job.file.url, upper_bound = true })
		end
	end
	local _, err = ya.image_show(cache, job.area)
	ya.preview_widget(job, err)
end

function M:seek(job)
	local h = cx.active.current.hovered
	if not h or h.url ~= job.file.url then
		return
	end
	local sign = job.units < 0 and -1 or 1
	local step = sign * math.max(1, math.floor(math.abs(job.units) * job.area.h / 10))
	ya.emit("peek", { math.max(0, cx.active.preview.skip + step), only_if = job.file.url })
end

return M
