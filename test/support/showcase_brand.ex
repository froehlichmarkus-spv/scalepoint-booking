defmodule Tymeslot.Test.ShowcaseBrand do
  @moduledoc """
  Installs one enabled brand marked `"showcase": true` for a test.

  The brand directory (`BRAND_CONFIG_DIR`) is swapped for a temporary copy of
  the test brands plus the showcase brand, and put back when the test exits.
  The environment is global, so a module using this must be `async: false`.
  """

  alias ExUnit.Callbacks
  alias Tymeslot.Brands

  @username "showcase-demo"

  @doc "The username of the showcase brand."
  @spec username() :: String.t()
  def username, do: @username

  @doc "Installs the showcase brand; the previous brand directory returns on exit."
  @spec install(keyword()) :: :ok
  def install(opts \\ []) do
    previous = System.get_env("BRAND_CONFIG_DIR")
    dir = Path.join(System.tmp_dir!(), "showcase-brands-#{System.unique_integer([:positive])}")
    File.mkdir_p!(dir)

    if previous do
      for file <- Path.wildcard(Path.join(previous, "*.json")),
          do: File.cp!(file, Path.join(dir, Path.basename(file)))
    end

    document = %{
      "key" => "showcase-test",
      "enabled" => true,
      "showcase" => Keyword.get(opts, :showcase, true),
      "name" => Keyword.get(opts, :name, "Showcase Test"),
      "username" => Keyword.get(opts, :username, @username),
      "owner_email" => "host@showcase.invalid",
      "notify_email" => "host@showcase.invalid"
    }

    File.write!(Path.join(dir, "showcase-test.json"), Jason.encode!(document))
    System.put_env("BRAND_CONFIG_DIR", dir)
    Brands.reload()

    Callbacks.on_exit(fn ->
      if previous,
        do: System.put_env("BRAND_CONFIG_DIR", previous),
        else: System.delete_env("BRAND_CONFIG_DIR")

      File.rm_rf!(dir)
      Brands.reload()
    end)

    :ok
  end
end
