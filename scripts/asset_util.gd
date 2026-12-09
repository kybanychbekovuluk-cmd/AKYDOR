class_name AssetUtil
extends RefCounted
## Helpers for loading generated assets directly from disk.
## Bypasses Godot's import pipeline so freshly generated files always work.

const AUDIO_DIR := "res://assets/generated/audio/"


static func load_texture(path: String, with_mipmaps: bool = true) -> Texture2D:
	# Prefer the imported resource (export-safe); fall back to reading the raw file,
	# which is what lets freshly generated PNGs work before the editor rescans.
	if ResourceLoader.exists(path):
		var res := ResourceLoader.load(path)
		if res is Texture2D:
			return res
	var img := Image.new()
	if img.load(path) != OK:
		push_warning("AssetUtil: could not load image %s" % path)
		return null
	if with_mipmaps:
		img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Reads a 16-bit PCM mono/stereo WAV written by the audio generator.
static func load_wav(path: String, loop: bool = false) -> AudioStreamWAV:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_warning("AssetUtil: could not open audio %s" % path)
		return null

	var header := f.get_buffer(4).get_string_from_ascii()
	if header != "RIFF":
		push_warning("AssetUtil: %s is not a RIFF file" % path)
		f.close()
		return null
	f.get_32() # riff size
	f.get_buffer(4) # WAVE

	var channels := 1
	var mix_rate := 22050
	var data := PackedByteArray()

	while f.get_position() < f.get_length():
		if f.get_position() + 8 > f.get_length():
			break
		var chunk_id := f.get_buffer(4).get_string_from_ascii()
		var chunk_size := f.get_32()
		if chunk_id == "fmt ":
			f.get_16() # audio format
			channels = f.get_16()
			mix_rate = f.get_32()
			f.get_32() # byte rate
			f.get_16() # block align
			f.get_16() # bits per sample (always 16 here)
			var extra := chunk_size - 16
			if extra > 0:
				f.get_buffer(extra)
		elif chunk_id == "data":
			var avail := f.get_length() - f.get_position()
			data = f.get_buffer(mini(chunk_size, avail))
		else:
			if chunk_size > 0:
				f.get_buffer(chunk_size)
	f.close()

	if data.is_empty():
		push_warning("AssetUtil: %s has no audio data" % path)
		return null

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = mix_rate
	stream.stereo = channels == 2
	stream.data = data
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		@warning_ignore("integer_division")
		stream.loop_end = data.size() / (2 * channels)
	return stream


static func audio_path(name: String) -> String:
	return AUDIO_DIR + name + ".wav"