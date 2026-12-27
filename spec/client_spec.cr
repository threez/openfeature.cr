require "./spec_helper"

private class RaisingProvider < OpenFeature::Providers::InMemory
  def resolve_boolean_value(flag_key : OpenFeature::FlagKey,
                            default : Bool = true,
                            ctx : OpenFeature::EvaluationContext? = nil) : OpenFeature::ResolutionDetails
    raise OpenFeature::ProviderError.new(:PARSE_ERROR, "bad flag file") if flag_key == "parse"
    raise "backend down"
  end
end

private def recording_hook(log : Array(String), name : String) : OpenFeature::Hooks::ProcHook
  OpenFeature::Hooks::ProcHook.new(
    before: OpenFeature::BeforeStageHook.new { |_, _| log << "before #{name}"; nil },
    after: OpenFeature::AfterStageHook.new { |_, _, _| log << "after #{name}"; nil },
    error: OpenFeature::ErrorStageHook.new { |_, _, _| log << "error #{name}"; nil },
    finally: OpenFeature::FinallyStageHook.new { |_, _| log << "finally #{name}"; nil })
end

module OpenFeature
  def self.without_default_provider(&)
    default = @@providers.delete(DEFAULT_PROVIDER_DOMAIN)
    yield
  ensure
    @@providers[DEFAULT_PROVIDER_DOMAIN] = default if default
  end
end

describe OpenFeature::Client do
  it "uses the provider of a domain when there is no default provider" do
    provider = OpenFeature::Providers::InMemory.new
    OpenFeature.set_provider(provider, domain: "only")
    OpenFeature.without_default_provider do
      OpenFeature.client("only").provider.should be(provider)
    end
  end

  describe "abnormal execution" do
    it "returns the default when the provider raises" do
      client = OpenFeature::Client.new(RaisingProvider.new)
      client.boolean_value("any", false).should be_false

      details = client.boolean_details("any", true)
      details.value.should be_true
      details.reason.should eq(OpenFeature::Reason::ERROR)
      details.error_code.should eq(OpenFeature::ErrorCode::GENERAL)
      details.error_message.should eq("backend down")

      client.boolean_details("parse", true).error_code.should eq(OpenFeature::ErrorCode::PARSE_ERROR)
    end

    it "returns the default when the flag has another type" do
      client = OpenFeature::Client.new(OpenFeature::Providers::InMemory.new(OpenFeature::Metadata{"flag" => "text"}))
      client.boolean_value("flag", true).should be_true
      client.number_value("flag", 3).should eq(3)
      client.object_value("flag", OpenFeature::Structure{"a" => 1}).should eq({"a" => 1})
      client.boolean_details("flag", true).error_code.should eq(OpenFeature::ErrorCode::TYPE_MISMATCH)

      client.provider.as(OpenFeature::Providers::InMemory).flags = OpenFeature::Metadata{"flag" => 1}
      client.string_value("flag", "default").should eq("default")
    end

    it "runs the error and finally hooks" do
      log = [] of String
      client = OpenFeature::Client.new(RaisingProvider.new)
      client.add_hook(recording_hook(log, "client"))
      client.boolean_value("any", true)
      log.should eq(["before client", "error client", "finally client"])
    end

    it "runs the error and finally hooks when a before hook raises" do
      log = [] of String
      client = OpenFeature::Client.new(OpenFeature::Providers::InMemory.new(OpenFeature::Metadata{"flag" => true}))
      client.add_hook(recording_hook(log, "first"))
      client.add_proc_hook before: OpenFeature::BeforeStageHook.new { |_, _| raise "hook failed" }
      client.boolean_value("flag", false).should be_false
      log.should eq(["before first", "error first", "finally first"])
    end

    it "runs the remaining hooks when an error or finally hook raises" do
      log = [] of String
      client = OpenFeature::Client.new(RaisingProvider.new)
      client.add_hook(recording_hook(log, "first"))
      client.add_proc_hook error: OpenFeature::ErrorStageHook.new { |_, _, _| raise "error hook failed" },
        finally: OpenFeature::FinallyStageHook.new { |_, _| raise "finally hook failed" }
      client.boolean_value("any", true).should be_true
      log.should eq(["before first", "error first", "finally first"])
    end
  end

  describe "hooks" do
    it "runs the after and finally hooks in reverse order" do
      log = [] of String
      client = OpenFeature::Client.new(OpenFeature::Providers::InMemory.new)
      client.add_hook(recording_hook(log, "client"))
      options = OpenFeature::EvaluationOptions.new
      options.add_hook(recording_hook(log, "invocation"))
      client.boolean_value("flag", true, options: options)
      log.should eq(["before client", "before invocation", "after invocation", "after client",
                     "finally invocation", "finally client"])
    end

    it "tells number hooks that the flag is a number" do
      type = nil
      client = OpenFeature::Client.new(OpenFeature::Providers::InMemory.new)
      client.add_proc_hook before: OpenFeature::BeforeStageHook.new { |ctx, _| type = ctx.flag_value_type; nil }
      client.number_value("flag", 1)
      type.should eq(OpenFeature::Type::Number)
    end

    it "adds a global hook object" do
      log = [] of String
      hook = recording_hook(log, "global")
      OpenFeature.add_hook(hook)
      begin
        OpenFeature::Client.new(OpenFeature::Providers::InMemory.new).boolean_value("flag", true)
      ensure
        OpenFeature.hooks.delete(hook)
      end
      log.should eq(["before global", "after global", "finally global"])
    end
  end

  describe "events" do
    it "reports changed flags" do
      provider = OpenFeature::Providers::InMemory.new
      client = OpenFeature::Client.new(provider)
      changed = [] of String
      client.add_handler(:CONFIGURATION_CHANGED) { |event| changed = event.flags_changed }
      provider.flags = OpenFeature::Metadata{"a" => true}
      changed.should eq(["a"])
      client.boolean_value("a", false).should be_true
    end

    it "stops when the client is removed from the provider" do
      provider = OpenFeature::Providers::InMemory.new
      client = OpenFeature::Client.new(provider)
      calls = 0
      client.add_handler(:CONFIGURATION_CHANGED) { calls += 1 }
      provider.remove_client(client)
      provider.flags = OpenFeature::Metadata.new
      calls.should eq(0)
    end

    it "runs the remaining handlers when one raises" do
      provider = OpenFeature::Providers::InMemory.new
      client = OpenFeature::Client.new(provider)
      calls = 0
      client.add_handler(:CONFIGURATION_CHANGED) { raise "handler failed" }
      client.add_handler(:CONFIGURATION_CHANGED) { calls += 1 }
      provider.flags = OpenFeature::Metadata.new
      calls.should eq(1)
    end

    it "ignores the removal of a handler that was never added" do
      client = OpenFeature::Client.new(OpenFeature::Providers::InMemory.new)
      handler = OpenFeature::Handler.new { }
      client.remove_handler(:ERROR, &handler)
      OpenFeature.remove_handler(:ERROR, &handler)
    end
  end

  it "builds evaluation details from single fields" do
    details = OpenFeature::FlagEvaluationDetails.new("flag", value: true, value_type: OpenFeature::Type::Boolean)
    details.flag_key.should eq("flag")
  end
end
