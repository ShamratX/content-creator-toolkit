const os = require("os");
const path = require("path");
const fs = require("fs");
const ffmpeg = require("fluent-ffmpeg");
const ffmpegPath = require("@ffmpeg-installer/ffmpeg").path;

ffmpeg.setFfmpegPath(ffmpegPath);

/** Muxes a music track onto a silent/generated video buffer, trimmed to the video's length (§5). */
function muxMusic(videoBuffer, musicBuffer) {
  return new Promise((resolve, reject) => {
    const tmp = os.tmpdir();
    const videoPath = path.join(tmp, `v_${Date.now()}.mp4`);
    const musicPath = path.join(tmp, `m_${Date.now()}.mp3`);
    const outPath = path.join(tmp, `out_${Date.now()}.mp4`);

    fs.writeFileSync(videoPath, videoBuffer);
    fs.writeFileSync(musicPath, musicBuffer);

    ffmpeg()
      .input(videoPath)
      .input(musicPath)
      .outputOptions(["-c:v", "copy", "-c:a", "aac", "-shortest", "-map", "0:v:0", "-map", "1:a:0"])
      .save(outPath)
      .on("end", () => {
        const result = fs.readFileSync(outPath);
        [videoPath, musicPath, outPath].forEach((p) => fs.unlink(p, () => {}));
        resolve(result);
      })
      .on("error", (err) => {
        [videoPath, musicPath, outPath].forEach((p) => fs.unlink(p, () => {}));
        reject(err);
      });
  });
}

/** Burns a small bottom-right watermark overlay into free-tier video output (§5, §9). */
function burnWatermark(videoBuffer) {
  return new Promise((resolve, reject) => {
    const tmp = os.tmpdir();
    const inPath = path.join(tmp, `wmin_${Date.now()}.mp4`);
    const outPath = path.join(tmp, `wmout_${Date.now()}.mp4`);
    fs.writeFileSync(inPath, videoBuffer);

    ffmpeg()
      .input(inPath)
      .videoFilters([
        {
          filter: "drawtext",
          options: {
            text: "Content Creator Toolkit",
            fontcolor: "white@0.65",
            fontsize: 18,
            x: "w-tw-16",
            y: "h-th-16",
          },
        },
      ])
      .outputOptions(["-c:a", "copy"])
      .save(outPath)
      .on("end", () => {
        const result = fs.readFileSync(outPath);
        [inPath, outPath].forEach((p) => fs.unlink(p, () => {}));
        resolve(result);
      })
      .on("error", (err) => {
        [inPath, outPath].forEach((p) => fs.unlink(p, () => {}));
        reject(err);
      });
  });
}

/** Cuts [startSeconds, endSeconds] out of a video, re-encoding for frame-accurate cuts (§5 Trim). */
function trimClip(videoBuffer, startSeconds, endSeconds) {
  return new Promise((resolve, reject) => {
    const tmp = os.tmpdir();
    const inPath = path.join(tmp, `trin_${Date.now()}.mp4`);
    const outPath = path.join(tmp, `trout_${Date.now()}.mp4`);
    fs.writeFileSync(inPath, videoBuffer);

    ffmpeg()
      .input(inPath)
      .setStartTime(startSeconds)
      .setDuration(endSeconds - startSeconds)
      .outputOptions(["-c:v", "libx264", "-preset", "veryfast", "-pix_fmt", "yuv420p", "-c:a", "aac", "-movflags", "+faststart"])
      .save(outPath)
      .on("end", () => {
        const result = fs.readFileSync(outPath);
        [inPath, outPath].forEach((p) => fs.unlink(p, () => {}));
        resolve(result);
      })
      .on("error", (err) => {
        [inPath, outPath].forEach((p) => fs.unlink(p, () => {}));
        reject(err);
      });
  });
}

module.exports = { muxMusic, burnWatermark, trimClip };
