Shader "Water/GerstnerFinal"
{
    Properties
    {

        [IntRange] _View ("Debug View (0-9)", Range(0, 9)) = 0

        [Toggle(_RIPPLES_ON)]    _RipplesOn    ("Fine ripples", Float) = 1
        [Toggle(_FOAM_ON)]       _FoamOn       ("Foam", Float) = 1
        [Toggle(_REFRACTION_ON)] _RefractionOn ("Refraction", Float) = 1

        [Enum(Mesh,0,Numerical,1,Analytical,2)] _NormalMode ("Normal source", Float) = 2
        _NormalEpsilon ("Numerical epsilon", Range(0.001, 1)) = 0.05

        [IntRange] _WaveCount ("Wave count", Range(1, 16)) = 8
        [IntRange] _Seed      ("Random seed", Range(0, 100)) = 7
        _WindDirection   ("Wind direction (degrees)", Range(0, 360)) = 0
        _DirectionSpread ("Direction spread (+/- degrees)", Range(0, 90)) = 70
        _MaxWavelength   ("Longest wavelength (m)", Range(5, 80)) = 28
        _MinWavelength   ("Shortest wavelength (m)", Range(1, 10)) = 2.5
        _TotalSteepness  ("Total steepness", Range(0, 1.2)) = 0.7
        _SteepnessJitter ("Steepness jitter", Range(0, 1)) = 0.3
        _AmplitudeScale  ("Amplitude scale", Range(0, 2)) = 1
        _SpeedScale      ("Speed scale", Range(0, 3)) = 1

        [Enum(Absorption,0,SimpleLerp,1)] _DepthModel ("Depth model", Float) = 0
        _ScatterColor ("Scatter color (deep water)", Color) = (0.0, 0.18, 0.24, 1)
        _Absorption ("Absorption per meter (rgb)", Vector) = (0.35, 0.08, 0.04, 0)
        _ShallowColor ("Simple model: shallow color", Color) = (0.25, 0.75, 0.7, 1)
        _DepthRange ("Simple model: depth range (m)", Range(0.5, 30)) = 8
        _RefractionStrength ("Refraction strength", Range(0, 0.3)) = 0.05
        _EdgeSoftness ("Shoreline softness (m)", Range(0.01, 2)) = 0.3

        _Smoothness         ("Smoothness", Range(0, 1)) = 0.9
        _SpecIntensity      ("Specular intensity", Range(0, 4)) = 1.5
        _FresnelF0          ("Fresnel F0", Range(0, 0.1)) = 0.02
        _ReflectionStrength ("Reflection strength", Range(0, 1)) = 1

        _RippleStrength     ("Ripple strength", Range(0, 0.5)) = 0.12
        _RippleScale        ("Ripple scale", Range(0.2, 6)) = 1.5
        _RippleSpeed        ("Ripple speed", Range(0, 1)) = 0.08
        _RippleFadeDistance ("Ripple fade distance (m)", Range(5, 200)) = 60

        _FoamColor          ("Foam color", Color) = (0.95, 0.97, 1, 1)
        _FoamScale          ("Foam noise scale", Range(0.1, 4)) = 0.8
        _FoamSpeed          ("Foam speed", Range(0, 1)) = 0.15
        _FoamBreakup        ("Foam breakup", Range(0, 1)) = 0.8
        _FoamSoftness       ("Foam edge softness", Range(0.01, 1)) = 0.15
        _ShoreFoamWidth     ("Shore foam width (m)", Range(0.05, 3)) = 0.8
        _ShoreFoamIntensity ("Shore foam intensity", Range(0, 1.5)) = 1
        _ShoreFoamPulse     ("Shore foam pulse speed", Range(0, 4)) = 1.2
        _CrestFoamThreshold ("Crest foam threshold", Range(0, 1)) = 0.85
        _CrestFoamIntensity ("Crest foam intensity", Range(0, 1.5)) = 1
    }

    SubShader
    {
        Tags { "RenderType"="Transparent" "Queue"="Transparent" "RenderPipeline"="UniversalPipeline" }

        Pass
        {
            Tags { "LightMode"="UniversalForward" }

            ZWrite On

            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag

            #pragma shader_feature_local_fragment _RIPPLES_ON
            #pragma shader_feature_local_fragment _FOAM_ON
            #pragma shader_feature_local_fragment _REFRACTION_ON

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareDepthTexture.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareOpaqueTexture.hlsl"

            CBUFFER_START(UnityPerMaterial)
                float  _View;

                float  _RipplesOn;
                float  _FoamOn;
                float  _RefractionOn;

                float  _NormalMode;
                float  _NormalEpsilon;

                float  _WaveCount;
                float  _Seed;
                float  _WindDirection;
                float  _DirectionSpread;
                float  _MaxWavelength;
                float  _MinWavelength;
                float  _TotalSteepness;
                float  _SteepnessJitter;
                float  _AmplitudeScale;
                float  _SpeedScale;

                float  _DepthModel;
                half4  _ScatterColor;
                float4 _Absorption;
                half4  _ShallowColor;
                float  _DepthRange;
                float  _RefractionStrength;
                float  _EdgeSoftness;

                float  _Smoothness;
                float  _SpecIntensity;
                float  _FresnelF0;
                float  _ReflectionStrength;

                float  _RippleStrength;
                float  _RippleScale;
                float  _RippleSpeed;
                float  _RippleFadeDistance;

                half4  _FoamColor;
                float  _FoamScale;
                float  _FoamSpeed;
                float  _FoamBreakup;
                float  _FoamSoftness;
                float  _ShoreFoamWidth;
                float  _ShoreFoamIntensity;
                float  _ShoreFoamPulse;
                float  _CrestFoamThreshold;
                float  _CrestFoamIntensity;
            CBUFFER_END

            float Hash21(float2 p)
            {
                p = frac(p * float2(123.34, 456.21));
                p += dot(p, p + 45.32);
                return frac(p.x * p.y);
            }

            float ValueNoise(float2 p)
            {
                float2 cell = floor(p);
                float2 f = frac(p);

                float2 u = f * f * (3.0 - 2.0 * f);

                float a = Hash21(cell);
                float b = Hash21(cell + float2(1, 0));
                float c = Hash21(cell + float2(0, 1));
                float d = Hash21(cell + float2(1, 1));

                return lerp(lerp(a, b, u.x), lerp(c, d, u.x), u.y);
            }

            float FBM(float2 p, int octaves)
            {
                const float2x2 rot = float2x2(0.8, -0.6, 0.6, 0.8);

                float sum = 0.0;
                float amplitude = 0.5;
                float total = 0.0;

                for (int i = 0; i < octaves; i++)
                {
                    sum += amplitude * ValueNoise(p);
                    total += amplitude;
                    p = mul(rot, p) * 2.03 + 17.1;
                    amplitude *= 0.5;
                }
                return sum / total;
            }

            float Hash11(float p)
            {
                p = frac(p * 0.1031);
                p *= p + 33.33;
                p *= p + p;
                return frac(p);
            }

            float WaveRand(float index, float channel)
            {
                return Hash11(index * 4.0 + channel + _Seed * 64.0);
            }

            float3 GerstnerWave(int index, int count, float3 p, float t, inout float3 dT, inout float3 dB)
            {
                float f = (float)index;
                float n = (float)count;

                float slot = (f + WaveRand(f, 1.0)) / n;
                float longest  = max(_MaxWavelength, _MinWavelength);
                float shortest = min(_MaxWavelength, _MinWavelength);
                float wavelength = longest * pow(shortest / longest, slot);

                float spread = _DirectionSpread * (0.5 + 0.5 * slot);
                float u = frac(f * 0.7548776662 + _Seed * 0.6180339887);
                float dirAngle = _WindDirection + (u * 2.0 - 1.0) * spread;
                float2 D = float2(cos(radians(dirAngle)), sin(radians(dirAngle)));

                float s = _TotalSteepness / n * (1.0 + (WaveRand(f, 2.0) * 2.0 - 1.0) * _SteepnessJitter);

                float phi = frac(f * 0.5698402910 + _Seed * 0.3819660113) * TWO_PI;

                float k = TWO_PI / wavelength;
                float omega = sqrt(9.81 * k) * _SpeedScale;
                float phase = k * dot(D, p.xz) - omega * t + phi;
                float a = s / k;

                float sinP = sin(phase);
                float cosP = cos(phase);

                dT += float3(-D.x * D.x * s * sinP,  D.x * s * cosP, -D.x * D.y * s * sinP);
                dB += float3(-D.x * D.y * s * sinP,  D.y * s * cosP, -D.y * D.y * s * sinP);

                return float3(D.x * a * cosP, a * sinP, D.y * a * cosP);
            }

            float3 Displace(float3 p0, out float3 dT, out float3 dB)
            {
                dT = float3(0, 0, 0);
                dB = float3(0, 0, 0);

                float3 offset = float3(0, 0, 0);
                int count = max((int)(_WaveCount + 0.5), 1);

                [loop]
                for (int i = 0; i < count; i++)
                {
                    offset += GerstnerWave(i, count, p0, _Time.y, dT, dB);
                }

                return p0 + offset * _AmplitudeScale;
            }

            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS   : NORMAL;
            };

            struct Varyings
            {
                float4 positionHCS : SV_POSITION;
                float3 normalWS    : TEXCOORD0;
                float3 positionWS  : TEXCOORD1;
                float4 screenPos   : TEXCOORD2;

                float  jacobian    : TEXCOORD3;
            };

            Varyings vert(Attributes IN)
            {
                Varyings OUT;

                float3 p0 = TransformObjectToWorld(IN.positionOS.xyz);

                float3 dT, dB;
                float3 positionWS = Displace(p0, dT, dB);

                float3 T = float3(1, 0, 0) + dT * _AmplitudeScale;
                float3 B = float3(0, 0, 1) + dB * _AmplitudeScale;

                float3 normalWS;
                if (_NormalMode < 0.5)
                {

                    normalWS = TransformObjectToWorldNormal(IN.normalOS);
                }
                else if (_NormalMode < 1.5)
                {

                    float3 unusedT, unusedB;
                    float3 Px = Displace(p0 + float3(_NormalEpsilon, 0, 0), unusedT, unusedB);
                    float3 Pz = Displace(p0 + float3(0, 0, _NormalEpsilon), unusedT, unusedB);
                    normalWS = normalize(cross(Pz - positionWS, Px - positionWS));
                }
                else
                {

                    normalWS = normalize(cross(B, T));
                }

                OUT.jacobian = T.x * B.z - B.x * T.z;

                OUT.positionHCS = TransformWorldToHClip(positionWS);
                OUT.normalWS    = normalWS;
                OUT.positionWS  = positionWS;
                OUT.screenPos   = ComputeScreenPos(OUT.positionHCS);
                return OUT;
            }

            half4 frag(Varyings IN) : SV_Target
            {
                float3 N = normalize(IN.normalWS);
                float distanceToCamera = length(IN.positionWS - _WorldSpaceCameraPos);

#if defined(_RIPPLES_ON)
                {

                    float rippleFade = saturate(1.0 - distanceToCamera / _RippleFadeDistance);

                    if (_RippleStrength > 0.0001 && rippleFade > 0.0)
                    {

                        float2 rp = IN.positionWS.xz * _RippleScale
                                  + float2(_Time.y * _RippleSpeed, _Time.y * _RippleSpeed * 0.7);
                        float e = 0.05;
                        float h  = FBM(rp, 3);
                        float hx = FBM(rp + float2(e, 0), 3);
                        float hz = FBM(rp + float2(0, e), 3);
                        float2 slope = float2(hx - h, hz - h) / e;

                        N = normalize(N + float3(-slope.x, 0.0, -slope.y) * _RippleStrength * rippleFade);
                    }
                }
#endif

                float3 V = normalize(_WorldSpaceCameraPos - IN.positionWS);

                Light mainLight = GetMainLight();
                float3 L = mainLight.direction;

                float NdotL = dot(N, L);
                float wrap = NdotL * 0.5 + 0.5;

                float2 screenUV = IN.screenPos.xy / IN.screenPos.w;
                float waterDepth = IN.screenPos.w;
                float rayScale = distanceToCamera / waterDepth;

                float sceneDepth = LinearEyeDepth(SampleSceneDepth(screenUV), _ZBufferParams);
                float thicknessStraight = max(sceneDepth - waterDepth, 0.0) * rayScale;

                float2 refractedUV = screenUV;
                float refractedDepth = sceneDepth;

#if defined(_REFRACTION_ON)
                {
                    float3 nView = TransformWorldToViewDir(N);
                    float3 flatView = TransformWorldToViewDir(float3(0, 1, 0));
                    float2 refractOffset = (nView.xy - flatView.xy) * _RefractionStrength;

                    float2 uvTry = screenUV + refractOffset * saturate(thicknessStraight);
                    float depthTry = LinearEyeDepth(SampleSceneDepth(uvTry), _ZBufferParams);

                    if (depthTry >= waterDepth)
                    {
                        refractedUV = uvTry;
                        refractedDepth = depthTry;
                    }
                }
#endif

                float thickness = max(refractedDepth - waterDepth, 0.0) * rayScale;
                float3 sceneColor = SampleSceneColor(refractedUV);

                float3 transmittance = exp(-_Absorption.rgb * thickness);
                float3 lightOnWater = SampleSH(N) + mainLight.color * wrap;

                float3 body;
                if (_DepthModel < 0.5)
                {
                    float3 scatter = _ScatterColor.rgb * lightOnWater;
                    body = sceneColor * transmittance + scatter * (1.0 - transmittance);
                }
                else
                {
                    float depth01 = saturate(thickness / _DepthRange);
                    body = lerp(_ShallowColor.rgb, _ScatterColor.rgb, depth01) * lightOnWater;
                }

                float NdotV = saturate(dot(N, V));
                float fresnel = _FresnelF0 + (1.0 - _FresnelF0) * pow(1.0 - NdotV, 5.0);

                float3 R = reflect(-V, N);
                float roughness = 1.0 - _Smoothness;
                float mip = PerceptualRoughnessToMipmapLevel(roughness);
                float4 env = SAMPLE_TEXTURECUBE_LOD(unity_SpecCube0, samplerunity_SpecCube0, R, mip);
                float3 reflection = DecodeHDREnvironment(env, unity_SpecCube0_HDR);

                float3 H = normalize(L + V);
                float shininess = exp2(10.0 * _Smoothness + 1.0);
                float spec = pow(saturate(dot(N, H)), shininess) * _SpecIntensity;
                if (NdotL <= 0.0) spec = 0.0;

                float edge = saturate(thickness / _EdgeSoftness);

                float foam = 0.0;

#if defined(_FOAM_ON)
                {

                    float2 foamUV = IN.positionWS.xz * _FoamScale
                                  + float2(_Time.y * _FoamSpeed, _Time.y * _FoamSpeed * 0.6);
                    float foamNoise = FBM(foamUV, 4);

                    float pulse = 0.75 + 0.25 * sin(_Time.y * _ShoreFoamPulse + foamNoise * TWO_PI);
                    float shoreMask = saturate(1.0 - thicknessStraight / (_ShoreFoamWidth * pulse));

                    float crestMask = saturate((_CrestFoamThreshold - IN.jacobian) / 0.2);

                    float foamMask = max(shoreMask * _ShoreFoamIntensity, crestMask * _CrestFoamIntensity);

                    foam = smoothstep(0.0, _FoamSoftness, foamMask - foamNoise * _FoamBreakup);
                }
#endif

                float thickness10 = saturate(thickness / 10.0);
                float compression = saturate(1.0 - IN.jacobian);

                float height = IN.positionWS.y - GetObjectToWorldMatrix()._m13;
                float height01 = saturate(height * 0.5 + 0.5);

                if (_View > 8.5) return half4(height01, height01, height01, 1);
                if (_View > 7.5) return half4(compression, compression, compression, 1);
                if (_View > 6.5) return half4(foam, foam, foam, 1);
                if (_View > 5.5) return half4(transmittance, 1);
                if (_View > 4.5) return half4(thickness10, thickness10, thickness10, 1);
                if (_View > 3.5) return half4(spec.xxx, 1);
                if (_View > 2.5) return half4(reflection, 1);
                if (_View > 1.5) return half4(fresnel.xxx, 1);
                if (_View > 0.5) return half4(N * 0.5 + 0.5, 1);

                float3 waterColor = body * (1.0 - fresnel * edge)
                                  + reflection * fresnel * edge * _ReflectionStrength
                                  + spec * edge * mainLight.color;

                float3 foamLit = _FoamColor.rgb * lightOnWater;
                float3 color = lerp(waterColor, foamLit, foam);

                return half4(color, 1);
            }
            ENDHLSL
        }
    }
}
