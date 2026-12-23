# Puma for the Docker container: TCP port, logs to stdout, single process.
threads_count = ENV.fetch("RAILS_MAX_THREADS", 5)
threads threads_count, threads_count
workers ENV.fetch("WEB_CONCURRENCY", 0).to_i
port ENV.fetch("PORT", 3000)
environment ENV.fetch("RAILS_ENV", "production")
pidfile "tmp/pids/puma.pid"
preload_app! if ENV.fetch("WEB_CONCURRENCY", 0).to_i > 0
