defmodule Tymeslot.SalesRooms.Storage do
  @moduledoc """
  Stores a sales-room image or brochure with the existing upload root.

  Images are checked by their bytes and written without metadata. Brochures
  must be PDFs under 20 MB and must not carry an action that would run when
  a browser opened them. PDF names are not on the public upload allowlist,
  so a brochure is only reachable through the download controller.
  """

  alias Tymeslot.Media.ImageMetadata
  alias Tymeslot.Media.MediaValidator
  alias Tymeslot.Media.Uploads

  @pdf_bytes 20_000_000
  @pdf_header "%PDF-"
  @rejected_pdf ~r/\/(JavaScript|JS|OpenAction|Launch|EmbeddedFile|AA)\b/

  @spec image_limit() :: pos_integer()
  def image_limit, do: Uploads.max_file_size(:image)

  @spec pdf_limit() :: pos_integer()
  def pdf_limit, do: @pdf_bytes

  @doc "Stores an image for `profile_id`. Returns the relative path."
  @spec store_image(integer(), Path.t()) :: {:ok, String.t()} | {:error, atom()}
  def store_image(profile_id, source) when is_integer(profile_id) and is_binary(source) do
    with {:ok, extension} <- ImageMetadata.extension(source),
         true <- MediaValidator.valid_image_file?(source),
         :ok <- strip_image(source, extension),
         {:ok, name} <-
           Uploads.store_atomically(
             source,
             image_dir(profile_id),
             Uploads.stored_name(extension),
             %{
               profile_id: profile_id,
               kind: :sales_room_image
             }
           ) do
      {:ok, Path.join(image_dir(profile_id), name)}
    else
      false -> {:error, :invalid_image}
      {:error, :invalid_image_format} -> {:error, :invalid_image}
      {:error, {:image_too_large, _over}} -> {:error, :too_large}
      {:error, reason} when is_atom(reason) -> {:error, reason}
      _other -> {:error, :invalid_image}
    end
  end

  @doc "Stores a brochure PDF for `profile_id`. Returns the relative path."
  @spec store_pdf(integer(), Path.t()) :: {:ok, String.t()} | {:error, atom()}
  def store_pdf(profile_id, source) when is_integer(profile_id) and is_binary(source) do
    with :ok <- validate_pdf(source),
         {:ok, name} <-
           Uploads.store_atomically(source, pdf_dir(profile_id), Uploads.stored_name(".pdf"), %{
             profile_id: profile_id,
             kind: :sales_room_pdf
           }) do
      {:ok, Path.join(pdf_dir(profile_id), name)}
    end
  end

  @doc "Reads a stored brochure when the path stays inside that profile's directory."
  @spec resolve_pdf(integer(), String.t()) :: {:ok, Path.t()} | :error
  def resolve_pdf(profile_id, relative) when is_integer(profile_id) and is_binary(relative) do
    prefix = pdf_dir(profile_id) <> "/"

    with true <- String.starts_with?(relative, prefix),
         {:ok, absolute} <- Uploads.resolve(relative),
         true <- File.regular?(absolute) do
      {:ok, absolute}
    else
      _other -> :error
    end
  end

  @spec validate_pdf(Path.t()) :: :ok | {:error, atom()}
  def validate_pdf(path) when is_binary(path) do
    with {:ok, stat} <- File.stat(path),
         :ok <- pdf_size(stat.size),
         {:ok, binary} <- File.read(path),
         :ok <- pdf_header(binary),
         :ok <- pdf_actions(binary) do
      :ok
    else
      {:error, reason} when is_atom(reason) -> {:error, reason}
      _other -> {:error, :invalid_pdf}
    end
  end

  defp pdf_size(size) when is_integer(size) and size > 0 and size <= @pdf_bytes, do: :ok
  defp pdf_size(size) when is_integer(size) and size > @pdf_bytes, do: {:error, :too_large}
  defp pdf_size(_size), do: {:error, :invalid_pdf}

  defp pdf_header(binary) do
    if String.starts_with?(binary, @pdf_header), do: :ok, else: {:error, :invalid_pdf}
  end

  defp pdf_actions(binary) do
    if Regex.match?(@rejected_pdf, binary), do: {:error, :unsafe_pdf}, else: :ok
  end

  defp strip_image(source, extension) do
    case ImageMetadata.strip(source, source, extension) do
      :ok -> :ok
      {:error, {:image_too_large, over}} -> {:error, {:image_too_large, over}}
      {:error, :busy} -> {:error, :busy}
      {:error, _reason} -> {:error, :invalid_image}
    end
  end

  defp image_dir(profile_id), do: "sales_rooms/#{profile_id}/images"
  defp pdf_dir(profile_id), do: "sales_rooms/#{profile_id}/documents"
end
