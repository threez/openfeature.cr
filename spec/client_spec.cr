require "./spec_helper"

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

  describe "hooks" do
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
