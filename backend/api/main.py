from fastapi import FastAPI,status
from fastapi.responses import HTMLResponse
from fastapi.middleware.cors import CORSMiddleware
from api.routers import users,tracks,poi,track_poi,user_poi_interactions,user_track_progession,auth,stats
import db.models


description = """"""



app = FastAPI(
    title="RuneMap API",
    description=description,
)

origins = ["*"]

app.add_middleware(
    CORSMiddleware,
    allow_origins=origins,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(users.router)
app.include_router(tracks.router)
app.include_router(poi.router)
app.include_router(track_poi.router)
app.include_router(user_track_progession.router)
app.include_router(user_poi_interactions.router)
app.include_router(stats.router)
app.include_router(auth.router)



@app.get("/", response_class=HTMLResponse)
async def api_root():
    """
    Renders a simple HTML landing page for the API.
    Provides links to the frontend and the API documentation.
    """
    api_title = "RuneMap API"
    api_version = "1.0.0"

    html_content = f"""
    <!DOCTYPE html>
    <html lang="en">
    <head>
        <meta charset="UTF-8">
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <title>{api_title}</title>
        <style>
            body {{ font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; display: flex; justify-content: center; align-items: center; height: 100vh; background-color: #f3f4f6; margin: 0; }}
            .container {{ text-align: center; background: white; padding: 3rem; border-radius: 12px; box-shadow: 0 4px 6px -1px rgba(0, 0, 0, 0.1); }}
            h1 {{ color: #1a2744; }}
            p {{ color: #6b7280; margin-bottom: 2rem; }}
            .btn {{ display: inline-block; padding: 10px 20px; margin: 5px; text-decoration: none; border-radius: 6px; font-weight: bold; transition: background-color 0.2s; }}
            .btn-primary {{ background-color: #2d6cdf; color: white; }}
            .btn-primary:hover {{ background-color: #1e4bb8; }}
            .btn-secondary {{ background-color: #e5e7eb; color: #1a2744; }}
            .btn-secondary:hover {{ background-color: #d1d5db; }}
        </style>
    </head>
    <body>
        <div class="container">
            <h1>Welcome to {api_title}</h1>
            <p>Version {api_version} - RuneMap app API</p>
            <div>
                <a href="/docs" class="btn btn-secondary">API Documentation</a>
            </div>
        </div>
    </body>
    </html>
    """
    return HTMLResponse(content=html_content)


@app.get("/ping",status_code=status.HTTP_200_OK)
async def ping():
    return {"status":"ok"}