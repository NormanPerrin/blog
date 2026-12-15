clear:
	rm -fr ./blog/dist/*

build-rss:
	node ./dist/rss/create-feeds.js

build-indexes:
	node ./dist/list-posts/list-posts.js

build-posts:
	node ./dist/build-posts/build-posts.js

sync-static:
	rsync -r blog/static/ blog/dist

build-blog:
	make clear
	npm run build
	make build-posts
	make build-indexes
	make sync-static
	make build-rss

dev:
	npm run build
	node dist/server/app.js

build-server:
	npm run build

deploy:
	make build-blog
	set -a && . ./.env && set +a && WRANGLER_HIDE_BANNER=true WRANGLER_CACHE_DIR=/tmp/wrangler-cache npx wrangler pages deploy blog/dist --project-name=nperrin --branch=main
