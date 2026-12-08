Shader "Water/GerstnerDepth"
{
    Properties
    {
        [Enum(Lit,0,Normals,1,Fresnel,2,Reflection,3,Specular,4,Thickness,5,Transmittance,6)] _View ("View", Float) = 0

        [Enum(Mesh,0,Numerical,1,Analytical,2)] _NormalMode ("Normal source", Float) = 2
        _NormalEpsilon ("Numerical epsilon", Range(0.001, 1)) = 0.05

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

        _AmplitudeScale ("Amplitude Scale", Range(0, 2)) = 1
        _SpeedScale     ("Speed Scale", Range(0, 3)) = 1
        _WaveA ("Wave A (dir deg, steepness, length, phase)", Vector) = (0, 0.25, 20, 0)
        _WaveB ("Wave B", Vector) = (25, 0.2, 11, 1.3)
        _WaveC ("Wave C", Vector) = (-35, 0.15, 6, 2.7)
        _WaveD ("Wave D", Vector) = (70, 0.1, 3.1, 4.0)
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

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareDepthTexture.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareOpaqueTexture.hlsl"

            CBUFFER_START(UnityPerMaterial)
                float  _View;
                float  _NormalMode;
                float  _NormalEpsilon;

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

                float  _AmplitudeScale;
                float  _SpeedScale;
                float4 _WaveA;
                float4 _WaveB;
                float4 _WaveC;
                float4 _WaveD;
            CBUFFER_END

            float3 GerstnerWave(float4 wave, float3 p, float t, inout float3 dT, inout float3 dB)
            {
                float2 D = float2(cos(radians(wave.x)), sin(radians(wave.x)));
                float k = TWO_PI / wave.z;
                float omega = sqrt(9.81 * k) * _SpeedScale;
                float phase = k * dot(D, p.xz) - omega * t + wave.w;

                float s = wave.y;   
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

                float3 offset = GerstnerWave(_WaveA, p0, _Time.y, dT, dB)
                              + GerstnerWave(_WaveB, p0, _Time.y, dT, dB)
                              + GerstnerWave(_WaveC, p0, _Time.y, dT, dB)
                              + GerstnerWave(_WaveD, p0, _Time.y, dT, dB);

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
            };

            Varyings vert(Attributes IN)
            {
                Varyings OUT;

                float3 p0 = TransformObjectToWorld(IN.positionOS.xyz);

                float3 dT, dB;
                float3 positionWS = Displace(p0, dT, dB);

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
                    float3 T = float3(1, 0, 0) + dT * _AmplitudeScale;
                    float3 B = float3(0, 0, 1) + dB * _AmplitudeScale;
                    normalWS = normalize(cross(B, T));
                }

                OUT.positionHCS = TransformWorldToHClip(positionWS);
                OUT.normalWS    = normalWS;
                OUT.positionWS  = positionWS;

                OUT.screenPos   = ComputeScreenPos(OUT.positionHCS);
                return OUT;
            }

            half4 frag(Varyings IN) : SV_Target
            {
                float3 N = normalize(IN.normalWS);
                float3 V = normalize(_WorldSpaceCameraPos - IN.positionWS);

                Light mainLight = GetMainLight();
                float3 L = mainLight.direction;

                float NdotL = dot(N, L);
                float wrap = NdotL * 0.5 + 0.5;            

                float2 screenUV = IN.screenPos.xy / IN.screenPos.w;
                float waterDepth = IN.screenPos.w;
                float rayScale = length(IN.positionWS - _WorldSpaceCameraPos) / waterDepth;

                float sceneDepth = LinearEyeDepth(SampleSceneDepth(screenUV), _ZBufferParams);
                float thicknessStraight = max(sceneDepth - waterDepth, 0.0) * rayScale;

                float3 nView = TransformWorldToViewDir(N);
                float3 flatView = TransformWorldToViewDir(float3(0, 1, 0));
                float2 refractOffset = (nView.xy - flatView.xy) * _RefractionStrength;

                float2 refractedUV = screenUV + refractOffset * saturate(thicknessStraight);

                float refractedDepth = LinearEyeDepth(SampleSceneDepth(refractedUV), _ZBufferParams);

                if (refractedDepth < waterDepth)
                {
                    refractedUV = screenUV;
                    refractedDepth = sceneDepth;
                }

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

 
                float thickness10 = saturate(thickness / 10.0);
                if (_View > 5.5) return half4(transmittance, 1);
                if (_View > 4.5) return half4(thickness10, thickness10, thickness10, 1);
                if (_View > 3.5) return half4(spec.xxx, 1);
                if (_View > 2.5) return half4(reflection, 1);
                if (_View > 1.5) return half4(fresnel.xxx, 1);
                if (_View > 0.5) return half4(N * 0.5 + 0.5, 1);


                float3 color = body * (1.0 - fresnel * edge)
                             + reflection * fresnel * edge * _ReflectionStrength
                             + spec * edge * mainLight.color;

                return half4(color, 1);
            }
            ENDHLSL
        }
    }
}