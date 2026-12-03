set -gx OCR_LLM_URL https://ninfer.fluxbase.be/v1
set -gx OCR_LLM_PROTOCOL openai
set -gx OCR_LLM_MODEL qwen3.8-27b
# ninfer checks the Cloudflare Access headers, not the token, but ocr refuses an empty one.
set -gx OCR_LLM_TOKEN ninfer
set -gx OCR_LLM_EXTRA_HEADERS "CF-Access-Client-Id=$CF_ACCESS_CLIENT_ID,CF-Access-Client-Secret=$CF_ACCESS_CLIENT_SECRET"
