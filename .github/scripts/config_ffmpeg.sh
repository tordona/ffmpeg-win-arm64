set -o pipefail

is_daily_build=$([[ "$release_tag" == *"daily-autobuild"* ]] && echo "true" || echo "false")

generic_options="$(jq -r \
  --arg version "$target_version" \
  --argjson is_daily_build "$is_daily_build" '
  def ver: split(".") | map(tonumber) | [.[0], (.[1] // 0), (.[2] // 0)];
  ($version | ver) as $v |
  [
    .options.generic[]
    | select(
        (if has("version") then
          (if (.version | has("min")) then (.version.min | ver) <= $v else true end) and
          (if (.version | has("max")) then $v <= (.version.max | ver) else true end)
        else true end) and
        (if $is_daily_build and has("daily") then (.daily | ascii_downcase) == "true" else true end)
      )
    | "--\(.status)-\(.option)"
  ]
  | join(" ")
' ../config/options.json)"
ffmpeg_lib_options="$(jq -r \
  --arg version "$target_version" \
  --argjson is_daily_build "$is_daily_build" '
  def ver: split(".") | map(tonumber) | [.[0], (.[1] // 0), (.[2] // 0)];
  ($version | ver) as $v |
  [
    .options.standard[], .options.essentials[] 
    | .[] 
    | select(
        (.version.min | ver) <= $v and 
        (if (.version | has("max")) then $v <= (.version.max | ver) else true end) and
        (if $is_daily_build and has("daily") then (.daily | ascii_downcase) == "true" else true end)
      ) 
    | "--enable-" + .option
  ] 
  | join(" ")
' ../config/options.json)"
if [[ "${build_type}" == "full" ]]; then
  ffmpeg_lib_options+=" "
  ffmpeg_lib_options+="$(jq -r \
    --arg version "$target_version" \
    --argjson is_daily_build "$is_daily_build" '
    def ver: split(".") | map(tonumber) | [.[0], (.[1] // 0), (.[2] // 0)];
    ($version | ver) as $v |
    [
      .options.full[] 
      | .[] 
      | select(
          (.version.min | ver) <= $v and 
          (if (.version | has("max")) then $v <= (.version.max | ver) else true end) and
          (if $is_daily_build and has("daily") then (.daily | ascii_downcase) == "true" else true end)
        ) 
      | "--enable-" + .option
    ] 
    | join(" ")
  ' ../config/options.json)"
fi
hotfix_options="$(jq -r \
  --arg version "$target_version" \
  --arg build_type "$build_type" \
  --argjson is_daily_build "$is_daily_build" '
  def ver: split(".") | map(tonumber) | [.[0], (.[1] // 0), (.[2] // 0)];
  ($version | ver) as $v |
  [
    (.hotfixes // [])[]
    | select(
        (if has("version") then
          (if (.version | has("min")) then (.version.min | ver) <= $v else true end) and
          (if (.version | has("max")) then $v <= (.version.max | ver) else true end)
        else true end) and
        (if has("build_type") then .build_type == $build_type else true end) and
        (if $is_daily_build and has("daily") then (.daily | ascii_downcase) == "true" else true end)
      )
    | "--\(.flag)=\u0027\(.value)\u0027"
  ]
  | join(" ")
' ../config/options.json)"
echo "📢 ${build_config} ${hotfix_options} ${generic_options} ${ffmpeg_lib_options}"
echo "${build_config} ${hotfix_options} ${generic_options} ${ffmpeg_lib_options}" | xargs ./configure | tee ${build_file_ref}
# declare -a verified_lib_options=()
# for option in $generic_options $full_lib_options; do
#   flag="${option#--*able}"
#   if grep -Eq -- "  --(enable|disable)$flag" "configure"; then
#       verified_lib_options+=("$option")
#   fi
# done
# echo "${build_config} ${verified_lib_options[@]}" | xargs ./configure