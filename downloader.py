import subprocess
import os
from playwright.sync_api import sync_playwright

def download_m3u8(m3u8_url, output_filename="output.mkv", testing=False, on_start=None, on_process=None):
    if output_filename.endswith(".mp4"):
        return _download_m3u8_as_mp4(m3u8_url, output_filename, testing, on_start, on_process)
    elif output_filename.endswith(".mkv"):
        return _download_m3u8_as_mkv(m3u8_url, output_filename, testing, on_start, on_process)
    else:
        raise ValueError("Unsupported file extension. Use .mp4 or .mkv")

def _download_m3u8_as_mp4(m3u8_url, output_filename, testing, on_start, on_process):
    # TESTING
    # Create a fake file for faster testing
    if testing:
        with open(output_filename, "w") as f:
            f.write("")
        return True

    """
    Downloads an M3U8 streaming playlist and saves it as a single MP4 file.
    """
    # FFmpeg flags: -i specifies input, -c copy copies audio/video streams without re-encoding
    # -bsf:a aac_adtstoasc fixes bitstream filtering issues for AAC audio tracks
    command = [
        'ffmpeg',
        '-y',                             # Automatically overwrite existing files
        '-http_persistent', '1',          # Persist the connection (Must be before -i)
        '-http_multiple', '1',             # Use multiple HTTP connections for HLS segments
        # Reconnect if the connection drops, e.g. after a long pause
        '-reconnect', '1', '-reconnect_streamed', '1', '-reconnect_delay_max', '30',
        '-fflags', '+genpts',             # Generate missing timestamps
        '-i', m3u8_url,
        '-c', 'copy', 
        '-avoid_negative_ts', 'make_zero',
        '-bsf:a', 'aac_adtstoasc', 
        output_filename
    ]
    
    try:
        print(f"Starting download for: {m3u8_url}")
        # Execute the FFmpeg command
        process = subprocess.Popen(command)
        if on_process:
            on_process(process)
        if on_start:
            try:
                process.wait(timeout=15)
            except subprocess.TimeoutExpired:
                on_start()
        returncode = process.wait()
        if returncode != 0:
            raise subprocess.CalledProcessError(returncode, command)
        print(f"Download complete! Saved as {output_filename}")
        return True
    except subprocess.CalledProcessError as e:
        print(f"An error occurred during downloading: {e}")
        if os.path.exists(output_filename):
            os.remove(output_filename)
        return False
    except FileNotFoundError:
        print("Error: FFmpeg is not installed or not found in your system PATH.")
        return False

def _download_m3u8_as_mkv(m3u8_url, output_filename, testing, on_start, on_process):
    """Download an HLS playlist to an MKV playable while it is being written."""
    # TESTING
    # Create a fake file for faster testing
    if testing:
        with open(output_filename, "w") as f:
            f.write("")
        return True

    # Some HLS video packets lack timestamps; decoding and re-encoding lets
    # FFmpeg generate timestamps before the Matroska muxer receives them.
    command = [
        'ffmpeg',
        '-y',
        '-http_persistent', '1',
        '-http_multiple', '1',
        '-reconnect', '1', '-reconnect_streamed', '1', '-reconnect_delay_max', '30',
        '-fflags', '+genpts',
        '-i', m3u8_url,
        '-map', '0:v',
        '-map', '0:a?',
        '-c:v', 'libx264',
        '-preset', 'veryfast',
        '-crf', '18',
        '-c:a', 'copy',
        '-bsf:a', 'aac_adtstoasc',
        '-f', 'matroska',
        output_filename
    ]

    try:
        print(f"Starting download for: {m3u8_url}")
        # Execute the FFmpeg command
        process = subprocess.Popen(command)
        if on_process:
            on_process(process)
        if on_start:
            try:
                process.wait(timeout=15)
            except subprocess.TimeoutExpired:
                on_start()
        returncode = process.wait()
        if returncode != 0:
            raise subprocess.CalledProcessError(returncode, command)
        print(f"Download complete! Saved as {output_filename}")
        return True
    except subprocess.CalledProcessError as e:
        print(f"An error occurred during downloading: {e}")
        if os.path.exists(output_filename):
            os.remove(output_filename)
        return False
    except FileNotFoundError:
        print("Error: FFmpeg is not installed or not found in your system PATH.")
        return False


def get_movie_download_link(movie_page_url) -> str:

    with sync_playwright() as p:
        browser = p.chromium.launch(headless=True)
        page = browser.new_page()
        
        page.goto(movie_page_url)
        
        # Define your element selector and the target attribute name
        selector = 'video[x-webkit-airplay="deny"]'
        attribute_name = "src" # Replace with whatever attribute you are waiting for

        # 1. Wait for the attribute to exist and grab it in one go
        attribute_value = page.wait_for_function(
            """
            ([sel, attr]) => {
                const el = document.querySelector(sel);
                // Returns the value (string) if it exists, otherwise returns null/false to keep waiting
                return el && el.hasAttribute(attr) ? el.getAttribute(attr) : false;
            }
            """,
            arg=[selector, attribute_name]
        ).json_value() # Evaluates the JS handle and extracts the string value
        
        browser.close()

        return attribute_value