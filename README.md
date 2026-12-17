# Wappalyzer for Ruby

Official Wappalyzer API v3 client. Requires Ruby 3.1+.

```sh
gem install wappalyzer-sdk
```

```ruby
require "wappalyzer_sdk"
client = Wappalyzer::Client.new
response = client.create_lookup({ targets: ["store.example"] })
puts response[:data]["items"][0]["technologies"][0]["name"]
```

The sample returns Shopify without a key. For live requests pass a server-side key to the constructor.
Use keyword arguments for `idempotency_key:` and `quote_id:`. Responses contain
`:status`, `:headers` and `:data`. Catch `Wappalyzer::ApiError` for HTTP errors.

Save a unique idempotency key before each billable request and reuse it only for identical retries.
For HTTP 202, wait for the indicated delay and fetch the job by ID.

[API guide and runnable examples](https://www.wappalyzer.com/docs/api/v3/sdks)
