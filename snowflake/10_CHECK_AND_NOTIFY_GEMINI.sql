CREATE OR REPLACE PROCEDURE YOUTUBE_AGENT_DB.AGENT_SCHEMA.CHECK_AND_NOTIFY_GEMINI()
RETURNS VARCHAR
LANGUAGE PYTHON
RUNTIME_VERSION = '3.13'
PACKAGES = ('snowflake-snowpark-python','requests')
HANDLER = 'main'
EXTERNAL_ACCESS_INTEGRATIONS = (YOUTUBE_GEMINI_TEAMS_ACCESS)
SECRETS = ('youtube_api_key'=YOUTUBE_AGENT_DB.AGENT_SCHEMA.YOUTUBE_API_KEY,'gemini_api_key'=YOUTUBE_AGENT_DB.AGENT_SCHEMA.GEMINI_API_KEY,'teams_webhook_url'=YOUTUBE_AGENT_DB.AGENT_SCHEMA.TEAMS_WEBHOOK_URL)
EXECUTE AS OWNER
AS '
import _snowflake
import requests
import time
import re
from datetime import datetime, timedelta

CONFIG = {
    ''max_videos'': 3,
    ''hours'': 720,
    ''min_duration'': 1,
    ''min_length'': 1000,
    ''min_length_force'': 800,
    ''max_video_minutes'': 60,
    ''video_retry'': 2,
    ''text_retry'': 4,
    ''video_retry_force'': 3,
    ''text_retry_force'': 5,
    ''video_timeout'': 600,
    ''retry_wait'': 30,
    ''wait_between'': 90,
    ''wait_fallback'': 20,
}

GEMINI_URL = ''https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent''

def get_secret(name):
    return _snowflake.get_generic_secret_string(name)

def parse_duration(duration):
    if not duration:
        return 0
    total_seconds = 0
    hours = re.search(r''(\\d+)H'', duration)
    minutes = re.search(r''(\\d+)M'', duration)
    seconds = re.search(r''(\\d+)S'', duration)
    if hours:
        total_seconds += int(hours.group(1)) * 3600
    if minutes:
        total_seconds += int(minutes.group(1)) * 60
    if seconds:
        total_seconds += int(seconds.group(1))
    return total_seconds / 60.0

def escape_sql(text):
    return text.replace("''", "''''") if text else ""

def youtube_request(api_key, endpoint, params):
    params[''key''] = api_key
    r = requests.get(f''https://www.googleapis.com/youtube/v3/{endpoint}'', params=params, timeout=30)
    return r.json() if r.status_code == 200 else {}

def fetch_recent_videos(api_key, channel_id, hours):
    data = youtube_request(api_key, ''search'', {
        ''channelId'': channel_id,
        ''part'': ''snippet'',
        ''type'': ''video'',
        ''order'': ''date'',
        ''maxResults'': 10,
        ''publishedAfter'': (datetime.utcnow() - timedelta(hours=hours)).isoformat() + ''Z''
    })
    return [{
        ''video_id'': item[''id''][''videoId''],
        ''title'': item[''snippet''][''title''],
        ''published_at'': item[''snippet''][''publishedAt'']
    } for item in data.get(''items'', [])]

def get_video_details(api_key, video_id):
    data = youtube_request(api_key, ''videos'', {''id'': video_id, ''part'': ''snippet,contentDetails''})
    if data.get(''items''):
        item = data[''items''][0]
        content_details = item.get(''contentDetails'', {})
        return {
            ''title'': item[''snippet''][''title''],
            ''description'': item[''snippet''][''description''],
            ''channel'': item[''snippet''][''channelTitle''],
            ''duration'': content_details.get(''duration'', ''PT0S'')
        }
    return {}

def get_base_prompt(video_url):
    return f"""以下のSnowflake関連YouTube動画を日本語で要約してください。

## 出力形式（厳守）

### 📌 3行でわかるこの動画
* 重要ポイント1（1文）
* 重要ポイント2（1文）
* 重要ポイント3（1文）

### 📝 概要
動画の内容を3-5文で簡潔に説明。

### 1. メインコンテンツ
- **トピック1** [MM:SS]({video_url}&t=XXs)
    - 詳細説明
- **トピック2** [MM:SS]({video_url}&t=XXs)
    - 詳細説明

## 要約ルール
- 日本語で出力
- 専門用語はそのまま使用
- タイムスタンプ必須
- 推測は「（推測）」を付ける"""

def get_snowvillage_prompt(video_url, title, description, minutes):
    header = f"タイトル: {title}\\nURL: {video_url}\\n長さ: 約{minutes}分\\n\\n説明文:\\n{description[:10000]}\\n\\n"
    base = get_base_prompt(video_url)
    sample = """

### 特別指示（SnowVillage）
SnowVillageはSnowflake日本コミュニティです。
タイトルや説明文の情報（Vol番号、Week番号、テーマ）を活用して要約を生成してください。
説明文が短くても、Snowflakeの一般的な知識を活用して具体的な内容を補完してください。
ただし、確実でない情報には「（推測）」を付けてください。"""
    return header + base + sample

def get_standard_prompt(video_url, title, description, minutes):
    header = f"タイトル: {title}\\nURL: {video_url}\\n長さ: 約{minutes}分\\n\\n説明文:\\n{description[:10000]}\\n\\n"
    base = get_base_prompt(video_url)
    extra = "\\n\\n### 3. こんな人におすすめ\\n対象者を2個。各1-2行で具体的に。"
    return header + base + extra

def build_prompt(video_url, title, description, minutes, mode):
    if mode == ''video'':
        return get_base_prompt(video_url)
    elif mode == ''snowvillage'':
        return get_snowvillage_prompt(video_url, title, description, minutes)
    else:
        return get_standard_prompt(video_url, title, description, minutes)

def call_gemini(api_key, payload, timeout=180):
    headers = {''Content-Type'': ''application/json'', ''x-goog-api-key'': api_key}
    try:
        r = requests.post(GEMINI_URL, headers=headers, json=payload, timeout=timeout)
        if r.status_code == 200:
            return r.json()[''candidates''][0][''content''][''parts''][0][''text''], None
        return None, "レート制限" if r.status_code == 429 else f"APIエラー{r.status_code}"
    except Exception as e:
        return None, str(e)[:50]

def try_video_analysis(api_key, video_url, prompt, retry_count, timeout):
    cfg = CONFIG
    best_summary, best_mode = None, None
    
    for retry in range(retry_count):
        payload = {
            ''contents'': [{''parts'': [
                {''fileData'': {''mimeType'': ''video/mp4'', ''fileUri'': video_url}},
                {''text'': prompt}
            ]}],
            ''generationConfig'': {''temperature'': 0.3 + retry * 0.1, ''maxOutputTokens'': 2500}
        }
        
        summary, err = call_gemini(api_key, payload, timeout)
        
        if summary and len(summary) >= cfg[''min_length'']:
            return summary, None, ''video''
        
        if summary and (not best_summary or len(summary) > len(best_summary)):
            best_summary, best_mode = summary, ''video''
        
        if retry < retry_count - 1:
            time.sleep(cfg[''retry_wait''])
    
    return best_summary, best_mode, None

def try_text_analysis(api_key, prompt, retry_count, min_length):
    cfg = CONFIG
    best_summary = None
    
    for retry in range(retry_count):
        payload = {
            ''contents'': [{''parts'': [{''text'': prompt}]}],
            ''generationConfig'': {''temperature'': 0.4 + retry * 0.1, ''maxOutputTokens'': 2500}
        }
        
        summary, err = call_gemini(api_key, payload)
        
        if summary and len(summary) >= min_length:
            return summary, None
        
        if summary and (not best_summary or len(summary) > len(best_summary)):
            best_summary = summary
        
        if retry < retry_count - 1:
            time.sleep(cfg[''wait_fallback''])
    
    return best_summary, "要約品質不足"

def summarize(api_key, video_id, title, description, duration, force):
    cfg = CONFIG
    video_url = f"https://www.youtube.com/watch?v={video_id}"
    minutes = int(parse_duration(duration))
    
    is_snowvillage = ''snowvillage'' in title.lower() or ''frosty'' in title.lower()
    mode = ''snowvillage'' if is_snowvillage else ''standard''
    
    video_retry = cfg[''video_retry_force''] if force else cfg[''video_retry'']
    text_retry = cfg[''text_retry_force''] if force else cfg[''text_retry'']
    min_len = cfg[''min_length_force''] if force else cfg[''min_length'']
    
    if minutes <= cfg[''max_video_minutes'']:
        prompt = build_prompt(video_url, title, description, minutes, ''video'')
        summary, err, result_mode = try_video_analysis(api_key, video_url, prompt, video_retry, cfg[''video_timeout''])
        if summary and len(summary) >= min_len:
            return summary, None, result_mode or ''video''
    
    prompt = build_prompt(video_url, title, description, minutes, mode)
    summary, err = try_text_analysis(api_key, prompt, text_retry, min_len)
    
    if summary:
        return summary, None, mode
    
    return None, err or "要約失敗", None

def send_teams(webhook, title, video_id, summary, channel, mode):
    url = f"https://www.youtube.com/watch?v={video_id}"
    
    if len(summary) > 2800:
        summary = summary[:2750] + "\\n\\n...(続きは動画で)"
    
    payload = {
        "type": "message",
        "attachments": [{
            "contentType": "application/vnd.microsoft.card.adaptive",
            "content": {
                "$schema": "http://adaptivecards.io/schemas/adaptive-card.json",
                "type": "AdaptiveCard",
                "version": "1.4",
                "msteams": {"width": "Full"},
                "body": [
                    {"type": "TextBlock", "text": f"🎬 [{title}]({url})", "weight": "bolder", "size": "large", "wrap": True, "color": "accent"},
                    {"type": "TextBlock", "text": f"📺 {channel}", "size": "small", "isSubtle": True},
                    {"type": "TextBlock", "text": summary, "wrap": True, "size": "small"}
                ]
            }
        }]
    }
    
    try:
        r = requests.post(webhook, json=payload, timeout=30)
        return r.status_code in [200, 202]
    except:
        return False

def main(session):
    cfg = CONFIG
    keys = {
        ''youtube_api_key'': get_secret(''youtube_api_key''),
        ''gemini_api_key'': get_secret(''gemini_api_key''),
        ''teams_webhook_url'': get_secret(''teams_webhook_url'')
    }
    
    channels = session.sql("""
        SELECT CHANNEL_ID, CHANNEL_NAME, PRIORITY, FORCE_VIDEO_ANALYSIS 
        FROM CHANNEL_CONFIG 
        WHERE IS_ACTIVE = TRUE 
        ORDER BY PRIORITY
    """).collect()
    
    if not channels:
        return "監視対象なし"
    
    processed = {r[''VIDEO_ID''] for r in session.table(''PROCESSED_VIDEOS'').select(''VIDEO_ID'').collect()}
    
    videos = []
    for ch in channels:
        for v in fetch_recent_videos(keys[''youtube_api_key''], ch[''CHANNEL_ID''], cfg[''hours'']):
            if v[''video_id''] not in processed:
                v.update({
                    ''channel_id'': ch[''CHANNEL_ID''],
                    ''channel_name'': ch[''CHANNEL_NAME''],
                    ''priority'': ch[''PRIORITY''],
                    ''force'': ch[''FORCE_VIDEO_ANALYSIS''] or False
                })
                videos.append(v)
    
    videos.sort(key=lambda x: (x[''priority''], x[''published_at'']), reverse=True)
    videos.sort(key=lambda x: x[''priority''])
    
    done, sent, skipped, errors = 0, 0, 0, []
    
    for v in videos[:cfg[''max_videos''] + 5]:
        if done >= cfg[''max_videos'']:
            break
        
        details = get_video_details(keys[''youtube_api_key''], v[''video_id''])
        if not details:
            continue
        
        duration_mins = parse_duration(details[''duration''])
        if duration_mins < cfg[''min_duration'']:
            session.sql(f"""
                INSERT INTO PROCESSED_VIDEOS (video_id, channel_id, title, published_at, summary, teams_sent, processed_at)
                VALUES (''{v[''video_id'']}'', ''{v[''channel_id'']}'', ''{escape_sql(details[''title''])}'', 
                        ''{v[''published_at'']}'', ''スキップ（短い動画）'', FALSE,
                        CONVERT_TIMEZONE(''UTC'', ''Asia/Tokyo'', CURRENT_TIMESTAMP())::TIMESTAMP_NTZ)
            """).collect()
            skipped += 1
            continue
        
        if done > 0:
            time.sleep(cfg[''wait_between''])
        
        summary, err, mode = summarize(
            keys[''gemini_api_key''],
            v[''video_id''],
            details[''title''],
            details[''description''],
            details[''duration''],
            v[''force'']
        )
        
        if err:
            errors.append(f"{v[''video_id'']}: {err}")
            continue
        
        teams_ok = send_teams(
            keys[''teams_webhook_url''],
            details[''title''],
            v[''video_id''],
            summary,
            details[''channel''],
            mode
        )
        
        session.sql(f"""
            INSERT INTO PROCESSED_VIDEOS (video_id, channel_id, title, published_at, summary, teams_sent, processed_at)
            VALUES (''{v[''video_id'']}'', ''{v[''channel_id'']}'', ''{escape_sql(details[''title''])}'', 
                    ''{v[''published_at'']}'', ''{escape_sql(summary)}'', {teams_ok},
                    CONVERT_TIMEZONE(''UTC'', ''Asia/Tokyo'', CURRENT_TIMESTAMP())::TIMESTAMP_NTZ)
        """).collect()
        
        done += 1
        if teams_ok:
            sent += 1
    
    return f"処理完了: {done}件処理, {sent}件送信"
';