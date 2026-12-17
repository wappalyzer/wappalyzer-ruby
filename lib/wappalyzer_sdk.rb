# frozen_string_literal: true

require "json"
require "net/http"
require "uri"

module Wappalyzer
  class ApiError < StandardError
    attr_reader :status, :data, :headers

    def initialize(status, data, headers)
      @status, @data, @headers = status, data, headers
      super("Wappalyzer returned HTTP #{status}")
    end
  end

  class Client
    def initialize(key = nil, base_url: "https://api.wappalyzer.com/v3")
      uri = URI(base_url)
      unless uri.host && (uri.scheme == "https" || (uri.scheme == "http" && uri.host == "127.0.0.1"))
        raise ArgumentError, "Use an HTTPS API endpoint"
      end
      @base_url = base_url.delete_suffix("/")
      @key = key
    end

    # Retrieve the machine-readable OpenAPI 3.1 specification
    def get_open_api_spec(**options)
      request(:get, "/openapi.json", {}, **options)
    end

    # List or search detected technologies in the public catalog
    def list_technologies(query = {}, **options)
      request(:get, "/technologies", query, **options)
    end

    # List technology categories in the public catalog
    def list_categories(**options)
      request(:get, "/categories", {}, **options)
    end

    # Price any billable v3 operation before spending credits or cash
    def create_quote(body, **options)
      request(:post, "/quotes", body, **options)
    end

    # Search companies by name or brand to discover candidate websites
    def search_companies(body, **options)
      request(:post, "/companies/search", body, **options)
    end

    # Resolve one company name to its best-matching primary hostname
    def resolve_company(body, **options)
      request(:post, "/companies/resolve", body, **options)
    end

    # Look up technologies and enrichment for one or more websites (stored or live)
    def create_lookup(body, **options)
      request(:post, "/lookups", body, **options)
    end

    # Retrieve dated technology change history and detection evidence for a website
    def get_website_history(host, query = {}, **options)
      request(:get, "/websites/#{segment(host)}/history", query, **options)
    end

    # List observed website-serving subdomains for a domain
    def list_domain_subdomains(domain, query = {}, **options)
      request(:get, "/domains/#{segment(domain)}/subdomains", query, **options)
    end

    # Verify one or more email addresses via SMTP checks
    def verify_emails(body, **options)
      request(:post, "/verify", body, **options)
    end

    # Count a v5 audience (0 credits) or pull metered rows (1 credit/row, min 10)
    def query_audience(body, **options)
      request(:post, "/audiences/query", body, **options)
    end

    # Compute a single-dimension distribution breakdown for a v5 audience (1 credit)
    def breakdown_audience(body, **options)
      request(:post, "/audiences/breakdown", body, **options)
    end

    # Start an asynchronous snapshot-pinned audience export (1 credit/row, min 10)
    def create_export(body, **options)
      request(:post, "/exports", body, **options)
    end

    # Poll status and fetch results for an asynchronous v3 job
    def get_job(id, **options)
      request(:get, "/jobs/#{segment(id)}", {}, **options)
    end

    # Read Watchlist changes and completed lead list export events
    def list_workflow_events(query = {}, **options)
      request(:get, "/events", query, **options)
    end

    # Read remaining API credits, wallet credits, effective access rail, and per-key monthly cap
    def get_credit_balance(**options)
      request(:get, "/credits/balance", {}, **options)
    end

    # Poll an accountless `402` order using its `ordtok_...` capability token
    def get_order(id, **options)
      request(:get, "/orders/#{segment(id)}", {}, **options)
    end

    private

    def segment(value)
      raise ArgumentError, "Invalid path parameter" if ["", ".", ".."].include?(value.to_s)

      URI.encode_www_form_component(value).gsub("+", "%20")
    end

    def request(method, path, params, idempotency_key: nil, quote_id: nil, payment_token: nil, payment_signature: nil)
      uri = URI(@base_url + path)
      uri.query = URI.encode_www_form(params) if method == :get && !params.empty?
      req = method == :get ? Net::HTTP::Get.new(uri) : Net::HTTP::Post.new(uri)
      req["Accept"] = "application/json"
      req["Authorization"] = "Bearer #{@key}" if @key
      req["Idempotency-Key"] = idempotency_key if idempotency_key
      req["Wappalyzer-Quote-Id"] = quote_id if quote_id
      req["Wappalyzer-Payment-Token"] = payment_token if payment_token
      req["Payment-Signature"] = payment_signature if payment_signature
      if method == :post
        req["Content-Type"] = "application/json"
        req.body = JSON.generate(params)
      end
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = uri.scheme == "https"
      http.max_retries = 0
      http.read_timeout = http.open_timeout = http.write_timeout = 45
      response = http.request(req)
      status = response.code.to_i
      headers = response.each_header.to_h
      unless response.is_a?(Net::HTTPSuccess)
        error = begin
          JSON.parse(response.body.to_s)
        rescue JSON::ParserError
          {}
        end
        raise ApiError.new(status, error, headers)
      end
      { status: status, headers: headers, data: JSON.parse(response.body) }
    end
  end
end
